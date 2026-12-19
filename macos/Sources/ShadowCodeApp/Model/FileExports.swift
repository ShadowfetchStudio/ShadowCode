import Foundation
import Observation

/// Share one ordered queue across the room, memory and diagnostics panels.
/// A later Save to the same URL must not finish ahead of an older request.
@MainActor @Observable
final class FileExports {
    typealias Write = @Sendable (Data, URL) throws -> Void
    private let write: Write
    @ObservationIgnored private var pending: [Task<Bool, Never>] = []
    private(set) var showingProgress = false

    init(write: @escaping Write = { try $0.write(to: $1, options: .atomic) }) {
        self.write = write
    }

    @discardableResult
    func save(to url: URL, contents: @escaping @Sendable () async throws -> Data,
              onFailure: @escaping @MainActor (UserFacingError) -> Void) -> Task<Bool, Never> {
        let previous = pending.last
        let job = Task { [write] in
            _ = await previous?.value
            let progress = Task {
                try await Task.sleep(for: .milliseconds(200))
                if !Task.isCancelled { showingProgress = true }
            }
            defer {
                progress.cancel()
                pending.removeFirst()
                if pending.isEmpty { showingProgress = false }
            }
            do {
                let data = try await contents()
                try await withCheckedThrowingContinuation { (done: CheckedContinuation<Void, Error>) in
                    DispatchQueue.global(qos: .userInitiated).async {
                        done.resume(with: Result { try write(data, url) })
                    }
                }
                return true
            } catch {
                onFailure(UserFacingError(message: "Couldn’t save \(url.lastPathComponent)",
                                          nextStep: error.localizedDescription))
                return false
            }
        }
        pending.append(job)
        return job
    }

    /// Quit waits for the actual write. An error keeps the window open.
    func settle() async -> Bool {
        while !pending.isEmpty {
            for job in pending {
                guard await job.value else { return false }
            }
        }
        return true
    }
}
