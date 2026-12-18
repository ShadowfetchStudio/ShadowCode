import CryptoKit
import Darwin
import Foundation

/// Owned by the coordinator. Keep the inode, never a second in-memory text snapshot.
/// Some tools open a file, pause and write through that descriptor after a rename.
final class RetiredFile {
    private let descriptor: Int32
    private var previous: stat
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

    func rescue() throws -> URL? {
        var info = stat()
        guard fstat(descriptor, &info) == 0 else { throw POSIXError(.EIO) }
        guard info.st_size != previous.st_size ||
              info.st_mtimespec.tv_sec != previous.st_mtimespec.tv_sec ||
              info.st_mtimespec.tv_nsec != previous.st_mtimespec.tv_nsec ||
              info.st_ctimespec.tv_sec != previous.st_ctimespec.tv_sec ||
              info.st_ctimespec.tv_nsec != previous.st_ctimespec.tv_nsec else { return nil }
        // An external rename must never redirect these bytes to another directory.
        let data = try GuardedFileReplace.contents(descriptor)
        // A writer can set the original mtime after an equal-length edit. A metadata
        // change alone must not generate another saved copy.
        let updated = SHA256.hash(data: data)
        guard updated != fingerprint else { previous = info; return nil }
        let copy = try GuardedFileReplace.keep(data, beside: original, directory: directory)
        previous = info
        fingerprint = updated
        return copy
    }
}
