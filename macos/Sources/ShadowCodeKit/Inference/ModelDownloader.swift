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
        try await download(id: model.id, name: model.name, from: model.downloadURL, fileName: model.fileName,
                           sizeBytes: model.sizeBytes, sha256: model.sha256, into: directory, progress: progress)
    }

    /// Downloads one pinned file: refuses anything but HTTPS (loopback HTTP is allowed for
    /// tests), then checks the exact size and SHA-256 before moving it into `directory`.
    public func download(id: String, name: String, from url: URL, fileName: String, sizeBytes: Int64, sha256: String,
                         into directory: URL, progress: @escaping @Sendable (DownloadProgress) -> Void) async throws -> URL {
        guard url.scheme == "https" || (url.scheme == "http" && ["127.0.0.1", "localhost", "::1"].contains(url.host ?? "")) else {
            throw ShadowError.processFailed("ShadowCode only downloads over HTTPS. Nothing was downloaded.")
        }
        guard sizeBytes >= 0 else { throw ShadowError.invalidInput("A download needs a known file size.") }
        let manager = FileManager.default
        try manager.createDirectory(at: directory, withIntermediateDirectories: true)
        let values = try? directory.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
        if let free = values?.volumeAvailableCapacityForImportantUsage, free - (2 << 30) < sizeBytes {
            throw ShadowError.unavailable(reason: "There isn't enough free space for \(name) (\(ByteCountFormatter.string(fromByteCount: sizeBytes, countStyle: .file)) plus room to spare).",
                                          nextStep: "Free up some space, then try again.")
        }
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
            let temporary = directory.appendingPathComponent(".\(UUID().uuidString).partial")
            try Data().write(to: temporary, options: .withoutOverwriting)
            defer { try? manager.removeItem(at: temporary) }
            try await transfer.receive(url, into: temporary)
            try transfer.checkCancellation()
            let attributes = try manager.attributesOfItem(atPath: temporary.path)
            guard (attributes[.size] as? NSNumber)?.int64Value == sizeBytes else {
                throw ShadowError.processFailed("The saved file has an unexpected size. Nothing was installed.")
            }
            progress(DownloadProgress(modelID: id, phase: .verifying, received: sizeBytes, total: sizeBytes))
            let hash = try await Task.detached(priority: .userInitiated) {
                try transfer.checkCancellation()
                return try FileHash.sha256(temporary) { _ in try transfer.checkCancellation() }
            }.value
            guard hash == sha256 else {
                throw ShadowError.processFailed("The downloaded file didn't match its published checksum. Nothing was installed.")
            }
            try transfer.checkCancellation()
            // Both files are on the same volume. A failed rename leaves the old copy intact.
            guard rename(temporary.path, destination.path) == 0 else {
                throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
            }
            progress(DownloadProgress(modelID: id, phase: .installed, received: sizeBytes, total: sizeBytes))
            return destination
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
