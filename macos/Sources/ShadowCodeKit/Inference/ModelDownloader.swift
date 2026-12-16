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
public final class ModelDownloader: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {
    private let lock = NSLock()
    private var onProgress: [Int: @Sendable (Int64, Int64) -> Void] = [:]
    private var tasks: [String: URLSessionDownloadTask] = [:]
    private lazy var session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 60
        configuration.timeoutIntervalForResource = 6 * 60 * 60
        configuration.httpAdditionalHeaders = ["User-Agent": "ShadowCode/3.0"]
        return URLSession(configuration: configuration, delegate: self, delegateQueue: nil)
    }()

    public override init() { super.init() }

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
        let values = try? directory.deletingLastPathComponent().resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
        if let free = values?.volumeAvailableCapacityForImportantUsage, free < sizeBytes + (2 << 30) {
            throw ShadowError.unavailable(reason: "There isn't enough free space for \(name) (\(ByteCountFormatter.string(fromByteCount: sizeBytes, countStyle: .file)) plus room to spare).",
                                          nextStep: "Free up some space, then try again.")
        }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let temporary: URL = try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                if Task.isCancelled {
                    continuation.resume(throwing: ShadowError.cancelled)
                    return
                }
                let task = session.downloadTask(with: url)
                lock.withLock {
                    tasks[id] = task
                    onProgress[task.taskIdentifier] = { received, total in
                        progress(DownloadProgress(modelID: id, phase: .downloading, received: received,
                                                  total: total > 0 ? total : sizeBytes))
                    }
                    completions[task.taskIdentifier] = { result in continuation.resume(with: result) }
                    staging[task.taskIdentifier] = directory.appendingPathComponent(".\(fileName).partial")
                }
                task.resume()
            }
        } onCancel: {
            self.cancel(id)
        }
        lock.withLock { tasks[id] = nil }
        progress(DownloadProgress(modelID: id, phase: .verifying, received: sizeBytes, total: sizeBytes))
        let size = (try FileManager.default.attributesOfItem(atPath: temporary.path)[.size] as? NSNumber)?.int64Value ?? -1
        guard size == sizeBytes else {
            try? FileManager.default.removeItem(at: temporary)
            throw ShadowError.processFailed("The download was \(size) bytes, not the expected \(sizeBytes). Nothing was installed.")
        }
        let hash = try await Task.detached(priority: .userInitiated) { try FileHash.sha256(temporary) }.value
        guard hash == sha256 else {
            try? FileManager.default.removeItem(at: temporary)
            throw ShadowError.processFailed("The downloaded file didn't match its published checksum. Nothing was installed.")
        }
        let destination = directory.appendingPathComponent(fileName)
        try? FileManager.default.removeItem(at: destination)
        try FileManager.default.moveItem(at: temporary, to: destination)
        progress(DownloadProgress(modelID: id, phase: .installed, received: size, total: size))
        return destination
    }

    public func cancel(_ modelID: String) {
        lock.withLock { tasks[modelID] }?.cancel()
    }

    public func invalidate() {
        let active = lock.withLock { () -> [URLSessionDownloadTask] in
            let list = Array(tasks.values)
            tasks.removeAll()
            return list
        }
        for task in active { task.cancel() }
        session.invalidateAndCancel()
    }

    private var completions: [Int: (Result<URL, Error>) -> Void] = [:]
    private var staging: [Int: URL] = [:]

    public func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64,
                           totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        lock.withLock { onProgress[downloadTask.taskIdentifier] }?(totalBytesWritten, totalBytesExpectedToWrite)
    }

    public func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        let (completion, target) = lock.withLock {
            (completions.removeValue(forKey: downloadTask.taskIdentifier), staging[downloadTask.taskIdentifier])
        }
        guard let completion, let target else { return }
        let status = (downloadTask.response as? HTTPURLResponse)?.statusCode ?? 0
        guard status == 200 else {
            completion(.failure(ShadowError.processFailed("The download server answered \(status).")))
            return
        }
        do {
            try? FileManager.default.removeItem(at: target)
            try FileManager.default.moveItem(at: location, to: target)
            completion(.success(target))
        } catch {
            completion(.failure(error))
        }
    }

    public func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        let completion = lock.withLock { () -> ((Result<URL, Error>) -> Void)? in
            onProgress[task.taskIdentifier] = nil
            staging[task.taskIdentifier] = nil
            return completions.removeValue(forKey: task.taskIdentifier)
        }
        guard let completion else { return }
        if let error = error as? URLError, error.code == .cancelled {
            completion(.failure(ShadowError.cancelled))
        } else {
            completion(.failure(ShadowError.processFailed(error?.localizedDescription ?? "The download stopped.")))
        }
    }
}
