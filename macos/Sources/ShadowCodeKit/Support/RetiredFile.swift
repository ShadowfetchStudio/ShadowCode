import CryptoKit
import Darwin
import Foundation

/// Owned by the coordinator. Keep the inode, never a second in-memory text snapshot.
/// Some tools open a file, pause and write through that descriptor after a rename.
final class RetiredFile {
    private let descriptor: Int32
    private var previous: stat
    private var observing: stat?
    private var fingerprint: SHA256.Digest
    private let directory: Int32
    let original: URL
    let roomID: String
    let expires = ContinuousClock.now.advanced(by: .seconds(30))

    init?(_ fd: Int32, stamp: stat, baseline: Data, original: URL, roomID: String) {
        let folder = open(original.deletingLastPathComponent().path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
        guard folder >= 0 else { return nil }
        let copy = fcntl(fd, F_DUPFD_CLOEXEC, 0)
        guard copy >= 0 else { close(folder); return nil }
        directory = folder
        descriptor = copy
        previous = stamp
        fingerprint = SHA256.hash(data: baseline)
        self.original = original
        self.roomID = roomID
    }

    deinit { close(descriptor); close(directory) }

    /// These bytes are being restored or kept by the synchronous save.
    /// Only subsequent edits need a second recovery copy.
    func updateBaseline(_ data: Data, stamp: stat) {
        previous = stamp
        observing = nil
        fingerprint = SHA256.hash(data: data)
    }

    func rescue(periodic: Bool = false) throws -> URL? {
        var info = stat()
        guard fstat(descriptor, &info) == 0 else { throw POSIXError(.EIO) }
        // Metadata is only a polling shortcut. At eviction, expiry and
        // quit, equal timestamps cannot rule out a same-length rewrite.
        if periodic, ContinuousClock.now < expires, GuardedFileReplace.sameStamp(info, previous) {
            observing = nil
            return nil
        }
        // Periodic checks can land between a truncate and the last write.
        // Wait for one stable interval. Always flush at eviction, expiry and quit.
        if periodic, ContinuousClock.now < expires,
           observing.map({ GuardedFileReplace.sameStamp($0, info) }) != true {
            observing = info
            return nil
        }
        observing = nil
        // Only equal lengths need a separate digest check before creating a file.
        // Hash and copy bounded chunks even if an editor appends a large payload.
        if info.st_size == previous.st_size {
            var check = SHA256()
            try GuardedFileReplace.scan(descriptor, size: info.st_size) { check.update(data: $0) }
            if check.finalize() == fingerprint { previous = info; return nil }
        }
        var digest = SHA256()
        let copy = try GuardedFileReplace.keep(beside: original, directory: directory) { output in
            try GuardedFileReplace.scan(descriptor, size: info.st_size) { bytes in
                try GuardedFileReplace.writeAll(output, bytes)
                digest.update(data: bytes)
            }
        }
        previous = info
        fingerprint = digest.finalize()
        return copy
    }
}
