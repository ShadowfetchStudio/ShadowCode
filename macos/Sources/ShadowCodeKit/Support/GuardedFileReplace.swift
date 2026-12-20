import Darwin
import Foundation

/// Replaces a file only while it still holds the bytes the caller last read.
///
/// Comparing the file and then writing it leaves a window in which another editor can save,
/// and an atomic write would silently discard that save. Here the new bytes are written next
/// to the file and the two are exchanged in one step (`renamex_np` with `RENAME_SWAP`). The
/// bytes that were displaced are then exactly the ones that were replaced: if they are not the
/// expected bytes, another program saved in between, and its file is swapped straight back.
///
/// Editors that ignore advisory locks can still write through a descriptor they opened
/// earlier. ShadowCode keeps every file it removes open until it has read it once more after
/// removing it, so a write that lands before that read is put back or kept, never dropped.
/// Room saves also retain displaced descriptors briefly so a delayed write can be recovered
/// without overwriting newer work. No exchange can prevent a writer keeping its old descriptor.
enum GuardedFileReplace {
    /// Never extract paths from human-readable errors. The coordinator records
    /// the exact file when it belongs to the room, and still reports it if logging fails.
    struct Kept: LocalizedError, CustomStringConvertible {
        let urls: [URL]
        init(url: URL, also: [URL] = []) { urls = [url] + also }
        var description: String {
            "Another editor saved at the same time. Review the saved files:\n" + urls.map(\.path).joined(separator: "\n")
        }
        var errorDescription: String? { description }
    }

    /// A room keeps watching the old descriptor after the synchronous
    /// exchange. Standalone saves still verify the last bytes before close.
    typealias Retire = (Int32, stat, Data) -> RetiredFile?

    /// Points at which tests can act as an uncooperative writer. The URL is the staging path
    /// beside the file.
    enum Phase { case exchanged, displacedVerified, restorationVerified, swappedBackVerified, proposalVerified, released }

    /// Returns true when `url` now holds `new`. Returns false, with the file as the other
    /// program left it, when the file no longer held `expected`. Throws on I/O failures and
    /// when a save can only be kept as a separate copy (the message names the copy).
    static func replace(_ url: URL, expected: Data, with new: Data, restoring: Bool = false,
                        observe: ((Phase, URL) -> Void)? = nil,
                        retired: Retire = { _, _, _ in nil }) throws -> Bool {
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
        guard isLinked(url, as: original), equals(fd, expected) else { return false }

        let staging = sibling(of: url, kept: false)
        let sfd = open(staging.path, O_RDWR | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0o600)
        guard sfd >= 0 else { throw posix(errno) }
        defer { close(sfd) }
        var proposed = stat()
        do {
            try writeAll(sfd, new)
            // Same permissions, access control list and extended attributes as the file it
            // replaces; the modification time stays new.
            guard fchmod(sfd, original.st_mode & 0o777) == 0 else { throw posix(errno) }
            try copyMetadata(from: fd, to: sfd)
            guard fstat(sfd, &proposed) == 0 else { throw posix(errno) }
        } catch {
            unlink(staging.path)
            throw error
        }
        guard renamex_np(staging.path, url.path, UInt32(RENAME_SWAP)) == 0 else {
            let code = errno
            unlink(staging.path)
            switch code {
            case ENOENT:
                // The file was removed or renamed away since it was read.
                return false
            case ENOTSUP, EINVAL, EXDEV:
                throw ShadowError.storage("This volume cannot safely exchange files. Save a separate copy and review it manually.")
            default:
                throw posix(code)
            }
        }
        observe?(.exchanged, staging)

        // `staging` now holds what `url` held at the moment of the exchange. Hold it open,
        // so bytes written to it after it is removed can still be read and put back.
        let dfd = open(staging.path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
        defer { if dfd >= 0 { close(dfd) } }
        var displaced = stat()
        let displacedIsOriginal = dfd >= 0 && fstat(dfd, &displaced) == 0
            && displaced.st_dev == original.st_dev && displaced.st_ino == original.st_ino
            && displaced.st_nlink == 1 && isLinked(staging, as: original) && equals(dfd, expected)
        guard displacedIsOriginal else {
            try swapBack(url, staging: staging, proposedFD: sfd, proposed: proposed, new: new, retired: retired, observe: observe)
            return false
        }
        observe?(.displacedVerified, staging)
        guard isLinked(staging, as: displaced) else { throw Kept(url: staging) }
        guard unlink(staging.path) == 0 else { throw Kept(url: staging) }
        // Unlink changes ctime. Take the baseline before reading either descriptor.
        // Another editor can write to the old one while the proposal is being read.
        _ = fstat(dfd, &displaced)
        let originalMatched = equals(dfd, expected)
        let proposalMatched = equals(sfd, new)
        observe?(.proposalVerified, staging)
        let updated = try handOff(dfd, stamp: displaced, baseline: expected, staging: staging,
                                  retired: retired, observe: observe)
        guard originalMatched, updated == nil else {
            let theirs = updated ?? expected
            // Bound recovery to one compensating exchange. A second writer
            // during restoration wins their own copy instead of another swap.
            if restoring { throw Kept(url: try keep(theirs, beside: url)) }
            return try putBack(theirs, at: url, replacing: new, observe: observe, retired: retired)
        }
        // A different editor may have renamed its own file into place
        // while the displaced descriptor was being checked.
        return proposalMatched && isLinked(url, as: proposed, matchingTime: true)
    }

    /// A writer can finish while the monitor duplicates the descriptor or
    /// inspects an older file. Check the actual bytes after that handoff.
    private static func handOff(_ fd: Int32, stamp: stat, baseline: Data, staging: URL, retired: Retire,
                                observe: ((Phase, URL) -> Void)?) throws -> Data? {
        let monitor = retired(fd, stamp, baseline)
        observe?(.released, staging)
        guard !equals(fd, baseline) else { return nil }
        var current = stat()
        guard fstat(fd, &current) == 0 else { throw posix(errno) }
        let updated = try contents(fd)
        monitor?.updateBaseline(updated, stamp: current)
        return updated
    }

    /// The displaced file was not the one ShadowCode read: another program saved just before
    /// the exchange. Put its file back and discard ShadowCode's proposal.
    private static func swapBack(_ url: URL, staging: URL, proposedFD: Int32, proposed: stat, new: Data,
                                 retired: Retire, observe: ((Phase, URL) -> Void)?) throws {
        // A third save can arrive while checking the displaced file. Never
        // knowingly exchange it back or discard it during rollback.
        guard isLinked(url, as: proposed), equals(proposedFD, new) else {
            throw Kept(url: staging)
        }
        guard renamex_np(staging.path, url.path, UInt32(RENAME_SWAP)) == 0 else {
            // Keep the other program's save where it is rather than lose it.
            throw Kept(url: staging)
        }
        guard isLinked(staging, as: proposed), equals(proposedFD, new) else {
            throw Kept(url: staging)
        }
        observe?(.swappedBackVerified, staging)
        guard isLinked(staging, as: proposed) else { throw Kept(url: staging) }
        guard unlink(staging.path) == 0 else { throw Kept(url: staging) }
        // An editor that opened the file while ShadowCode's version was in place wrote here.
        var retiredStamp = proposed
        _ = fstat(proposedFD, &retiredStamp)
        if let updated = try handOff(proposedFD, stamp: retiredStamp, baseline: new, staging: staging,
                                     retired: retired, observe: observe) {
            throw Kept(url: try keep(updated, beside: url))
        }
    }

    /// An editor wrote to the original file after it was displaced. Its bytes go back into
    /// place if ShadowCode's version is still untouched; otherwise they are kept beside it.
    private static func putBack(_ theirs: Data, at url: URL, replacing new: Data,
                                observe: ((Phase, URL) -> Void)?, retired: Retire) throws -> Bool {
        // Never hide a copy preserved by the compensating exchange. The editor
        // that opened the proposal can still be writing while we put it back.
        var additional: [URL] = []
        do {
            if try replace(url, expected: new, with: theirs, restoring: true, observe: { phase, file in
                if phase == .displacedVerified { observe?(.restorationVerified, file) }
            }, retired: retired) { return false }
        } catch let kept as Kept {
            additional = kept.urls
        } catch {
            // If the exchange is unavailable, save beside the current version.
        }
        throw Kept(url: try keep(theirs, beside: url), also: additional)
    }

    private static func sibling(of url: URL, kept: Bool) -> URL {
        var name = url.lastPathComponent
        let suffix = ".shadowcode-" + (kept ? "kept-" : "") + UUID().uuidString.prefix(12)
        while name.utf8.count + suffix.utf8.count > 254 { name.removeLast() }
        return url.deletingLastPathComponent().appendingPathComponent(".\(name)\(suffix)")
    }

    private static func keep(_ bytes: Data, beside url: URL) throws -> URL {
        try keep(beside: url, directory: AT_FDCWD) { try writeAll($0, bytes) }
    }

    static func keep(beside url: URL, directory: Int32, writeCopy: (Int32) throws -> Void) throws -> URL {
        let kept = sibling(of: url, kept: true)
        let fd = openat(directory, directory == AT_FDCWD ? kept.path : kept.lastPathComponent, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0o600)
        guard fd >= 0 else { throw posix(errno) }
        defer { close(fd) }
        try writeCopy(fd)
        return kept
    }

    /// Copies the access control list and extended attributes. Most files have neither, so
    /// this costs two system calls; `fcopyfile` took about 65 µs per save even then.
    private static func copyMetadata(from source: Int32, to target: Int32) throws {
        if let acl = acl_get_fd_np(source, ACL_TYPE_EXTENDED) {
            defer { acl_free(UnsafeMutableRawPointer(acl)) }
            guard acl_set_fd_np(target, acl, ACL_TYPE_EXTENDED) == 0 else { throw posix(errno) }
        }
        let size = flistxattr(source, nil, 0, 0)
        guard size >= 0 else { throw posix(errno) }
        if size == 0 { return }
        var names = [CChar](repeating: 0, count: size)
        let listed = flistxattr(source, &names, size, 0)
        guard listed >= 0 else { throw posix(errno) }
        var start = 0
        for end in 0..<listed where names[end] == 0 {
            defer { start = end + 1 }
            let name = String(decoding: names[start..<end].map { UInt8(bitPattern: $0) }, as: UTF8.self)
            let length = fgetxattr(source, name, nil, 0, 0, 0)
            guard length >= 0 else { throw posix(errno) }
            var value = [UInt8](repeating: 0, count: length)
            let read = fgetxattr(source, name, &value, length, 0, 0)
            guard read >= 0 else { throw posix(errno) }
            guard fsetxattr(target, name, value, read, 0, 0) == 0 else { throw posix(errno) }
        }
    }

    /// A writer can restore mtime, but an in-place rewrite also changes ctime.
    static func sameStamp(_ a: stat, _ b: stat) -> Bool {
        a.st_size == b.st_size && a.st_mtimespec.tv_sec == b.st_mtimespec.tv_sec &&
            a.st_mtimespec.tv_nsec == b.st_mtimespec.tv_nsec &&
            a.st_ctimespec.tv_sec == b.st_ctimespec.tv_sec && a.st_ctimespec.tv_nsec == b.st_ctimespec.tv_nsec
    }

    private static func isLinked(_ path: URL, as inode: stat, matchingTime: Bool = false) -> Bool {
        var info = stat()
        guard lstat(path.path, &info) == 0, info.st_dev == inode.st_dev, info.st_ino == inode.st_ino,
              info.st_nlink == 1 else { return false }
        return !matchingTime || (info.st_size == inode.st_size &&
            info.st_mtimespec.tv_sec == inode.st_mtimespec.tv_sec && info.st_mtimespec.tv_nsec == inode.st_mtimespec.tv_nsec)
    }

    private static let chunk = 1 << 18

    /// Compares a file's bytes with `data` in fixed-size chunks, without loading the file.
    static func equals(_ fd: Int32, _ data: Data) -> Bool {
        var info = stat()
        guard fstat(fd, &info) == 0, info.st_size == off_t(data.count) else { return false }
        let buffer = UnsafeMutableRawPointer.allocate(byteCount: min(chunk, max(1, data.count)), alignment: 16)
        defer { buffer.deallocate() }
        return data.withUnsafeBytes { raw in
            var offset = 0
            while offset < raw.count {
                let wanted = min(chunk, raw.count - offset)
                let read = pread(fd, buffer, wanted, off_t(offset))
                guard read == wanted, memcmp(buffer, raw.baseAddress! + offset, wanted) == 0 else { return false }
                offset += wanted
            }
            // Nothing beyond the expected end.
            var extra: UInt8 = 0
            return pread(fd, &extra, 1, off_t(raw.count)) == 0
        }
    }

    private static func contents(_ fd: Int32) throws -> Data {
        var info = stat()
        guard fstat(fd, &info) == 0 else { throw posix(errno) }
        var result = Data()
        try scan(fd, size: info.st_size) { result.append($0) }
        return result
    }

    /// Stop at the observed length. A writer appending continuously must not
    /// keep the coordinator busy indefinitely. Later changes get a fresh poll.
    static func scan(_ fd: Int32, size: off_t, consume: (Data) throws -> Void) throws {
        var buffer = Data(count: Int(min(off_t(chunk), max(0, size))))
        var offset: off_t = 0
        while offset < size {
            let wanted = Int(min(off_t(buffer.count), size - offset))
            let n = buffer.withUnsafeMutableBytes { pread(fd, $0.baseAddress, wanted, offset) }
            if n == 0 { break }
            if n < 0 {
                if errno == EINTR { continue }
                throw posix(errno)
            }
            try consume(buffer.prefix(n))
            offset += off_t(n)
        }
    }

    static func writeAll(_ fd: Int32, _ data: Data) throws {
        try data.withUnsafeBytes { raw in
            var offset = 0
            while offset < raw.count {
                let written = write(fd, raw.baseAddress! + offset, raw.count - offset)
                if written == 0 { throw posix(EIO) }
                if written < 0 {
                    if errno == EINTR { continue }
                    throw posix(errno)
                }
                offset += written
            }
        }
    }

    private static func posix(_ code: Int32) -> Error {
        POSIXError(POSIXErrorCode(rawValue: code) ?? .EIO)
    }
}
