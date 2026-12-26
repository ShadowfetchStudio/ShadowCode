import Darwin
import Foundation

public struct DownloadProgress: Sendable, Equatable {
    public enum Phase: Sendable, Equatable { case downloading, verifying, installed, failed(String), cancelled }
    public var modelID: String
    public var phase: Phase
    public var received: Int64
    public var total: Int64
    public var fraction: Double { total > 0 ? min(1, Double(received) / Double(total)) : 0 }

    public init(modelID: String, phase: Phase, received: Int64, total: Int64) {
        self.modelID = modelID; self.phase = phase; self.received = received; self.total = total
    }
}

/// Downloads a catalog model after the user agreed to its size and license, into a
/// partial file, then checks size and SHA-256 before moving it into place.
public final class ModelDownloader: @unchecked Sendable {
    private let lock = NSLock()
    private var active: [String: FileTransfer] = [:]
    private var invalidated = false

    public init() {}

    public func download(_ model: CatalogModel, into directory: URL,
                         progress: @escaping @Sendable (DownloadProgress) -> Void) async throws -> URL {
        try await download(model, into: directory, receipt: nil, progress: progress).file.url
    }

    /// An unowned file at a catalog name may be reused only if its checksum
    /// matches. Keep it user-owned even after a failed registration and retry.
    func download(_ model: CatalogModel, into directory: URL, receipt: String?,
                  progress: @escaping @Sendable (DownloadProgress) -> Void) async throws -> (file: VerifiedModelFile, reused: Bool) {
        try await receive(id: model.id, name: model.name, from: model.downloadURL, fileName: model.fileName,
                          sizeBytes: model.sizeBytes, sha256: model.sha256, into: directory,
                          policy: .catalog(receipt), progress: progress)
    }

    private enum Policy: Sendable {
        case catalog(String?)
        case update
    }

    static func isAllowedURL(_ url: URL) -> Bool {
        let scheme = url.scheme?.lowercased()
        return scheme == "https" || (scheme == "http" && ["127.0.0.1", "localhost", "::1"].contains(url.host?.lowercased() ?? ""))
    }

    /// Downloads one pinned file: refuses anything but HTTPS (loopback HTTP is allowed for
    /// tests), then checks the exact size and SHA-256 before moving it into `directory`.
    public func download(id: String, name: String, from url: URL, fileName: String, sizeBytes: Int64, sha256: String,
                         into directory: URL, progress: @escaping @Sendable (DownloadProgress) -> Void) async throws -> URL {
        try await receive(id: id, name: name, from: url, fileName: fileName, sizeBytes: sizeBytes, sha256: sha256,
                          into: directory, policy: .update, progress: progress).file.url
    }

    private func receive(id: String, name: String, from url: URL, fileName: String, sizeBytes: Int64, sha256: String,
                         into directory: URL, policy: Policy,
                         progress: @escaping @Sendable (DownloadProgress) -> Void) async throws -> (file: VerifiedModelFile, reused: Bool) {
        guard Self.isAllowedURL(url) else {
            throw ShadowError.processFailed("ShadowCode only downloads over HTTPS. Nothing was downloaded.")
        }
        guard !fileName.isEmpty, fileName != ".", fileName != "..",
              !fileName.contains("/"), !fileName.contains("\\"), !fileName.utf8.contains(0) else {
            throw ShadowError.invalidInput("The download file name isn't valid.")
        }
        guard sizeBytes >= 0 else { throw ShadowError.invalidInput("A download needs a known file size.") }
        let manager = FileManager.default
        try manager.createDirectory(at: directory, withIntermediateDirectories: true)
        let destination = directory.appendingPathComponent(fileName)
        let transfer = FileTransfer(destination: destination, size: sizeBytes) { received in
            progress(DownloadProgress(modelID: id, phase: .downloading, received: received, total: sizeBytes))
        }
        try lock.withLock {
            guard !invalidated else { throw ShadowError.cancelled }
            guard active[id] == nil, !active.values.contains(where: { $0.destination == destination }) else {
                throw ShadowError.conflict("A download for \(name) is already in progress.")
            }
            active[id] = transfer
        }
        defer { lock.withLock { active[id] = nil } }
        return try await withTaskCancellationHandler {
            try transfer.checkCancellation()
            let folder = open(directory.path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
            guard folder >= 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
            defer { close(folder) }
            var info = stat()
            if fstatat(folder, fileName, &info, AT_SYMLINK_NOFOLLOW) == 0, info.st_mode & S_IFMT == S_IFDIR {
                throw POSIXError(.EISDIR)
            }
            let previous = try ModelEntry.read(folder, fileName)
            let occupied = ShadowError.conflict("An item named \(fileName) already exists. Keep it or move it aside before downloading.")
            guard previous?.link == nil else { throw occupied }
            let reuse: Bool
            if case .catalog(let receipt) = policy, let previous {
                reuse = receipt != previous.receipt(imported: false)
            } else {
                reuse = false
            }
            let staging = reuse ? nil : try DownloadStaging(destination: destination)
            defer { staging?.finish() }
            if let staging {
                // A previous attempt can occupy most of the remaining capacity.
                let values = try? directory.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
                if let free = values?.volumeAvailableCapacityForImportantUsage, free - (2 << 30) < sizeBytes {
                    throw ShadowError.unavailable(reason: "There isn't enough free space for \(name) (\(ByteCountFormatter.string(fromByteCount: sizeBytes, countStyle: .file)) plus room to spare).",
                                                  nextStep: "Free up some space, then try again.")
                }
                try await transfer.receive(url, into: staging.file)
                try transfer.checkCancellation()
            }
            let candidate = staging?.file ?? destination
            let attributes = try manager.attributesOfItem(atPath: candidate.path)
            guard (attributes[.size] as? NSNumber)?.int64Value == sizeBytes else {
                if reuse { throw occupied }
                throw ShadowError.processFailed("The saved file has an unexpected size. Nothing was installed.")
            }
            progress(DownloadProgress(modelID: id, phase: .verifying, received: sizeBytes, total: sizeBytes))
            let verified = try await Task.detached(priority: .userInitiated) {
                try transfer.checkCancellation()
                return try VerifiedModelFile(candidate) { _ in try transfer.checkCancellation() }
            }.value
            guard verified.size == sizeBytes, verified.digest == sha256 else {
                if reuse { throw occupied }
                throw ShadowError.processFailed("The downloaded file didn't match its published checksum. Nothing was installed.")
            }
            try transfer.checkCancellation()
            let published: VerifiedModelFile
            if let staging {
                guard staging.ownsFiles else { throw ShadowError.conflict("The unfinished download has changed.") }
                try verified.check()
                let held = try HeldModel(directory: folder, name: candidate.lastPathComponent, action: .remove(verified.entry))
                defer { held.finish() }
                do { published = try held.publishDownload(verified, to: destination, replacing: previous) }
                catch {
                    // Discard only our own verified proposal, never a displaced save.
                    try? held.discard()
                    throw error
                }
            } else {
                guard verified.entry == previous else { throw ModelDeletion.changed }
                try verified.check()
                published = verified
            }
            progress(DownloadProgress(modelID: id, phase: .installed, received: sizeBytes, total: sizeBytes))
            try published.check()
            return (published, reuse)
        } onCancel: {
            transfer.cancel()
        }
    }

    public func cancel(_ modelID: String) {
        lock.withLock { active[modelID] }?.cancel()
    }

    public func invalidate() {
        let transfers = lock.withLock {
            invalidated = true
            return Array(active.values)
        }
        for transfer in transfers { transfer.cancel() }
    }
}

/// The lock survives closing the output stream for verification. After a
/// forced exit, only a retry of this destination can claim its exact partial.
struct DownloadStaging {
    let file: URL
    private let lease: URL
    private let handle: FileHandle
    private let original: stat

    init(destination: URL) throws {
        let folder = destination.deletingLastPathComponent()
        let key = FileHash.sha256(data: Data(destination.lastPathComponent.utf8))
        lease = folder.appendingPathComponent(".shadowcode-\(key).download")
        let flags = O_RDWR | O_CLOEXEC | O_EXLOCK | O_NONBLOCK | O_NOFOLLOW
        var fd: Int32 = -1
        var created = false
        for _ in 0..<3 {
            fd = open(lease.path, flags | O_CREAT | O_EXCL, 0o600)
            if fd >= 0 { created = true; break }
            if errno == EEXIST {
                fd = open(lease.path, flags)
                if fd >= 0 { break }
                if errno == ENOENT { continue }
            }
            break
        }
        guard fd >= 0 else {
            if errno == EWOULDBLOCK { throw ShadowError.conflict("Another download is using this file.") }
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
        handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        let prefix = "ShadowCode download v1 \(key) "
        let token: UUID
        if created {
            token = UUID()
        } else {
            var info = stat()
            guard fstat(fd, &info) == 0, info.st_mode & S_IFMT == S_IFREG,
                  info.st_uid == geteuid(), info.st_nlink == 1, info.st_size < 180 else {
                throw ShadowError.conflict("The download reservation is in use or unrecognized.")
            }
            if info.st_size == 0 {
                // An interrupted process created the lease file before writing its record;
                // because we hold the exclusive lock, it is safe to reclaim it.
                token = UUID()
            } else {
                guard let data = try handle.read(upToCount: 180), let record = String(data: data, encoding: .utf8),
                      record.hasPrefix(prefix), let id = UUID(uuidString: String(record.dropFirst(prefix.count).prefix(36))) else {
                    throw ShadowError.conflict("The download reservation is in use or unrecognized.")
                }
                token = id
                let previous = folder.appendingPathComponent(".shadowcode-\(token.uuidString).partial")
                if lstat(previous.path, &info) == 0 {
                    guard info.st_mode & S_IFMT == S_IFREG, info.st_uid == geteuid(), info.st_nlink == 1,
                          record == prefix + token.uuidString + " \(info.st_ino)" else {
                        throw ShadowError.conflict("The unfinished download has changed.")
                    }
                    guard unlink(previous.path) == 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
                }
            }
        }
        file = folder.appendingPathComponent(".shadowcode-\(token.uuidString).partial")
        do { try Data().write(to: file, options: .withoutOverwriting) }
        catch {
            if Self.ownsLease(handle: handle, lease: lease) { unlink(lease.path) }
            throw error
        }
        var info = stat()
        guard lstat(file.path, &info) == 0 else {
            let err = POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
            unlink(file.path)
            if Self.ownsLease(handle: handle, lease: lease) { unlink(lease.path) }
            throw err
        }
        original = info
        do {
            try handle.truncate(atOffset: 0)
            try handle.seek(toOffset: 0)
            try handle.write(contentsOf: Data((prefix + token.uuidString + " \(info.st_ino)").utf8))
        } catch { finish(); throw error }
    }

    var ownsFiles: Bool { ownsLease && isOriginalFile }

    private var ownsLease: Bool { Self.ownsLease(handle: handle, lease: lease) }

    private static func ownsLease(handle: FileHandle, lease: URL) -> Bool {
        var link = stat(), reservation = stat()
        return fstat(handle.fileDescriptor, &reservation) == 0 && lstat(lease.path, &link) == 0
            && link.st_dev == reservation.st_dev && link.st_ino == reservation.st_ino
    }

    private var isOriginalFile: Bool {
        var info = stat()
        return lstat(file.path, &info) == 0 && info.st_nlink == 1
            && info.st_dev == original.st_dev && info.st_ino == original.st_ino
    }

    func finish() {
        if isOriginalFile { unlink(file.path) }
        if ownsLease { unlink(lease.path) }
        try? handle.close()
    }
}

/// One serial delegate queue per transfer. Write each chunk straight to the
/// chosen volume. A download task would stage the entire file on the system disk.
private final class FileTransfer: NSObject, URLSessionDataDelegate, @unchecked Sendable {
    let destination: URL
    private let size: Int64
    private let report: @Sendable (Int64) -> Void
    private let lock = NSLock()
    private var task: URLSessionDataTask?
    private var cancelled = false

    // Set up before resume, then used only by this session's serial delegate.
    private var output: FileHandle?
    private var completion: CheckedContinuation<Void, Error>?
    private var failure: Error?
    private var received: Int64 = 0
    private var nextReport: ContinuousClock.Instant?

    init(destination: URL, size: Int64, report: @escaping @Sendable (Int64) -> Void) {
        self.destination = destination
        self.size = size
        self.report = report
    }

    func checkCancellation() throws {
        if lock.withLock({ cancelled }) { throw ShadowError.cancelled }
    }

    func cancel() {
        let pending = lock.withLock {
            cancelled = true
            return task
        }
        pending?.cancel()
    }

    func receive(_ url: URL, into temporary: URL) async throws {
        let file = try FileHandle(forWritingTo: temporary)
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 60
        configuration.timeoutIntervalForResource = 6 * 60 * 60
        configuration.httpAdditionalHeaders = ["User-Agent": "ShadowCode/3.0"]
        let session = URLSession(configuration: configuration, delegate: self, delegateQueue: nil)
        defer { session.invalidateAndCancel() }
        let request = session.dataTask(with: url)
        try await withCheckedThrowingContinuation { (reply: CheckedContinuation<Void, Error>) in
            output = file
            completion = reply
            let stopped = lock.withLock {
                task = request
                return cancelled
            }
            if stopped { request.cancel() } else { request.resume() }
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        guard let target = request.url, ModelDownloader.isAllowedURL(target) else {
            failure = ShadowError.processFailed("ShadowCode only downloads over HTTPS. Nothing was downloaded.")
            completionHandler(nil)
            task.cancel()
            return
        }
        completionHandler(request)
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        guard failure == nil, let output else { return }
        guard (dataTask.response as? HTTPURLResponse)?.statusCode == 200 else {
            dataTask.cancel()
            return
        }
        do {
            try checkCancellation()
            guard Int64(data.count) <= size - received else {
                throw ShadowError.processFailed("The download exceeded the expected \(size) bytes. Nothing was installed.")
            }
            try output.write(contentsOf: data)
            received += Int64(data.count)
            let now = ContinuousClock.now
            if now >= (nextReport ?? now) || received == size {
                report(received)
                nextReport = now + .milliseconds(100)
            }
        } catch {
            failure = error
            dataTask.cancel()
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard let completion else { return }
        self.completion = nil
        do { try output?.close() }
        catch { if failure == nil { failure = error } }
        output = nil
        lock.withLock { self.task = nil }
        let status = (task.response as? HTTPURLResponse)?.statusCode
        do {
            try checkCancellation()
            if let status, status != 200 {
                throw ShadowError.processFailed("The download server answered \(status).")
            }
            if let failure { throw failure }
            if let error { throw ShadowError.processFailed(error.localizedDescription) }
            guard status == 200, received == size else {
                throw ShadowError.processFailed("The download was \(received) bytes, not the expected \(size). Nothing was installed.")
            }
            completion.resume()
        } catch {
            completion.resume(throwing: error)
        }
    }
}
