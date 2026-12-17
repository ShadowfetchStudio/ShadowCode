import Darwin
import Foundation

/// Replaces a file only while it still holds the bytes the caller last read.
///
/// Comparing the file and then writing it leaves a window in which another editor can save,
/// and an atomic write would silently discard that save. Here the new bytes are written next
/// to the file and the two are exchanged in one step (`renamex_np` with `RENAME_SWAP`). The
/// bytes that were displaced are then exactly the ones that were replaced: if they are not the
/// expected bytes, another program saved in between, and its file is swapped straight back.
enum GuardedFileReplace {
    /// Returns true when `url` now holds `new`. Returns false, with the file as the other
    /// program left it, when the file no longer held `expected`. Throws on I/O failures.
    static func replace(_ url: URL, expected: Data, with new: Data) throws -> Bool {
        // Keep a cooperating writer's lock and a hard link intact. An advisory lock
        // cannot stop an uncooperative writer that has already opened the old inode.
        let fd = open(url.path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
        guard fd >= 0 else {
            if errno == ENOENT || errno == ELOOP { return false }
            throw posix(errno)
        }
        defer { close(fd) }
        var original = stat()
        guard fstat(fd, &original) == 0 else { throw posix(errno) }
        guard original.st_mode & S_IFMT == S_IFREG, original.st_nlink == 1 else { return false }
        guard flock(fd, LOCK_EX | LOCK_NB) == 0 else {
            if errno == EWOULDBLOCK { return false }
            throw posix(errno)
        }
        func matches(_ path: URL, inode: stat, bytes: Data) -> Bool {
            var info = stat()
            return lstat(path.path, &info) == 0 && info.st_dev == inode.st_dev
                && info.st_ino == inode.st_ino && info.st_nlink == 1
                && (try? Data(contentsOf: path)) == bytes
        }
        guard matches(url, inode: original, bytes: expected) else { return false }
        let staging = url.deletingLastPathComponent()
            .appendingPathComponent(".\(url.lastPathComponent).shadowcode-\(UUID().uuidString.prefix(8))")
        try new.write(to: staging, options: .withoutOverwriting)
        guard chmod(staging.path, original.st_mode & 0o777) == 0 else {
            let code = errno
            unlink(staging.path)
            throw posix(code)
        }
        var proposed = stat()
        guard lstat(staging.path, &proposed) == 0 else { throw posix(errno) }
        guard renamex_np(staging.path, url.path, UInt32(RENAME_SWAP)) == 0 else {
            let code = errno
            switch code {
            case ENOENT:
                // The file was removed or renamed away since it was read.
                unlink(staging.path)
                return false
            case ENOTSUP, EINVAL, EXDEV:
                unlink(staging.path)
                throw ShadowError.storage("This volume cannot safely exchange files. Save a separate copy and review it manually.")
            default:
                unlink(staging.path)
                throw posix(code)
            }
        }
        // `staging` now holds what `url` held at the moment of the exchange.
        guard matches(staging, inode: original, bytes: expected) else {
            // A third save can arrive while checking the displaced file. Never
            // knowingly exchange it back or discard it during rollback.
            guard matches(url, inode: proposed, bytes: new) else {
                throw ShadowError.storage("Multiple saves detected. Review the additional copy at \(staging.path).")
            }
            guard renamex_np(staging.path, url.path, UInt32(RENAME_SWAP)) == 0 else {
                // Keep the other program's save where it is rather than lose it.
                throw ShadowError.storage("Another program saved \(url.lastPathComponent) while ShadowCode was writing it. "
                                          + "Its version is kept at \(staging.path).")
            }
            guard matches(staging, inode: proposed, bytes: new) else {
                throw ShadowError.storage("Another edit arrived during recovery. Review the copy at \(staging.path).")
            }
            unlink(staging.path)
            return false
        }
        unlink(staging.path)
        return true
    }

    private static func posix(_ code: Int32) -> Error {
        POSIXError(POSIXErrorCode(rawValue: code) ?? .EIO)
    }
}
