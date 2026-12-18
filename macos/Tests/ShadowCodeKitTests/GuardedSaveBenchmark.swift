import Darwin
import Foundation
import Testing
@testable import ShadowCodeKit

/// Opt-in latency sweep: `SHADOWCODE_BENCH=1 swift test --filter GuardedSaveBenchmark`.
/// Build 904's replace, the first R15 fix (metadata copied with `fcopyfile`) and the current
/// one alternate (ABCCBA, reversed each round) in the same folder and process.
@Suite struct GuardedSaveBenchmark {
    @Test(.enabled(if: ProcessInfo.processInfo.environment["SHADOWCODE_BENCH"] == "1"))
    func sweep() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("sc-bench-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: root) }
        let file = root.appendingPathComponent("bench.txt")
        // `tagged` files carry an extended attribute; build 904 drops it, so it sits those out.
        let sizes: [(bytes: Int, calls: Int, tagged: Bool)] = [(4 << 10, 300, false), (64 << 10, 300, false), (1 << 20, 60, false),
                                                               (16 << 20, 10, false), (4 << 10, 300, true)]
        let rounds = Int(ProcessInfo.processInfo.environment["SHADOWCODE_BENCH_ROUNDS"] ?? "") ?? 5
        func run(_ variant: String, _ size: Int, _ calls: Int, _ tagged: Bool) throws -> Double {
            let a = Data(repeating: 0x61, count: size), b = Data(repeating: 0x62, count: size)
            try a.write(to: file)
            if tagged {
                let value = Array("bench".utf8)
                precondition(setxattr(file.path, "com.shadowcode.bench", value, value.count, 0, 0) == 0)
            }
            var samples: [Double] = []
            var current = a, next = b
            for _ in 0..<calls {
                let start = ContinuousClock.now
                let ok = switch variant {
                case "904": try LegacyGuardedFileReplace.replace(file, expected: current, with: next)
                case "r15-fcopyfile": try FcopyfileGuardedFileReplace.replace(file, expected: current, with: next)
                default: try GuardedFileReplace.replace(file, expected: current, with: next)
                }
                let elapsed = ContinuousClock.now - start
                precondition(ok)
                samples.append(Double(elapsed.components.attoseconds) / 1e12 + Double(elapsed.components.seconds) * 1e6)
                swap(&current, &next)
            }
            samples.sort()
            return samples[samples.count / 2]
        }
        var results: [String: [Double]] = [:]
        for round in 0..<rounds {
            for size in sizes {
                var order = size.tagged ? ["r15-fcopyfile", "r15"] : ["904", "r15-fcopyfile", "r15"]
                if round % 2 == 1 { order.reverse() }
                for variant in order + order.reversed() {
                    let key = "\(size.bytes)\(size.tagged ? "+xattr" : "") \(variant)"
                    results[key, default: []].append(try run(variant, size.bytes, size.calls, size.tagged))
                }
            }
        }
        for key in results.keys.sorted() {
            let values = results[key]!.sorted()
            let line = values.map { String(format: "%.1f", $0) }.joined(separator: " ")
            print("bench \(key): median of medians \(String(format: "%.1f", values[values.count / 2])) us [\(line)]")
        }
    }
}

/// Build 904's guarded replace, frozen for the interleaved comparison only.
enum LegacyGuardedFileReplace {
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

/// The first R15 fix, which copied metadata with `fcopyfile`, frozen for comparison only.
enum FcopyfileGuardedFileReplace {
    /// Returns true when `url` now holds `new`. Returns false, with the file as the other
    /// program left it, when the file no longer held `expected`. Throws on I/O failures and
    /// when a save can only be kept as a separate copy (the message names the copy).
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
        guard isLinked(url, as: original), equals(fd, expected) else { return false }

        let staging = url.deletingLastPathComponent()
            .appendingPathComponent(".\(url.lastPathComponent).shadowcode-\(UUID().uuidString.prefix(8))")
        let sfd = open(staging.path, O_RDWR | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0o600)
        guard sfd >= 0 else { throw posix(errno) }
        defer { close(sfd) }
        var proposed = stat()
        do {
            try writeAll(sfd, new)
            // Same permissions, access control list and extended attributes as the file it
            // replaces; the modification time stays new.
            guard fchmod(sfd, original.st_mode & 0o777) == 0,
                  fcopyfile(fd, sfd, nil, copyfile_flags_t(COPYFILE_ACL | COPYFILE_XATTR)) == 0,
                  fstat(sfd, &proposed) == 0 else { throw posix(errno) }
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

        // `staging` now holds what `url` held at the moment of the exchange. Hold it open,
        // so bytes written to it after it is removed can still be read and put back.
        let dfd = open(staging.path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
        defer { if dfd >= 0 { close(dfd) } }
        var displaced = stat()
        let displacedIsOriginal = dfd >= 0 && fstat(dfd, &displaced) == 0
            && displaced.st_dev == original.st_dev && displaced.st_ino == original.st_ino
            && displaced.st_nlink == 1 && isLinked(staging, as: original) && equals(dfd, expected)
        guard displacedIsOriginal else {
            try swapBack(url, staging: staging, proposedFD: sfd, proposed: proposed, new: new)
            return false
        }
        unlink(staging.path)
        // Anything an editor wrote through an older descriptor before this read is caught.
        guard equals(dfd, expected) else {
            let theirs = contents(dfd)
            return try putBack(theirs, at: url, replacing: new)
        }
        // Another program may have renamed over, or rewritten, ShadowCode's file since the
        // exchange. Then the file is theirs and the save is not reported.
        let stillOurs = isLinked(url, as: proposed) && sameContentStamp(url, as: proposed)
        return stillOurs
    }

    /// The displaced file was not the one ShadowCode read: another program saved just before
    /// the exchange. Put its file back and discard ShadowCode's proposal.
    private static func swapBack(_ url: URL, staging: URL, proposedFD: Int32, proposed: stat, new: Data) throws {
        // A third save can arrive while checking the displaced file. Never
        // knowingly exchange it back or discard it during rollback.
        guard isLinked(url, as: proposed), equals(proposedFD, new) else {
            throw ShadowError.storage("Multiple saves detected. Review the additional copy at \(staging.path).")
        }
        guard renamex_np(staging.path, url.path, UInt32(RENAME_SWAP)) == 0 else {
            // Keep the other program's save where it is rather than lose it.
            throw ShadowError.storage("Another program saved \(url.lastPathComponent) while ShadowCode was writing it. "
                                      + "Its version is kept at \(staging.path).")
        }
        guard isLinked(staging, as: proposed), equals(proposedFD, new) else {
            throw ShadowError.storage("Another edit arrived during recovery. Review the copy at \(staging.path).")
        }
        unlink(staging.path)
        // An editor that opened the file while ShadowCode's version was in place wrote here.
        if !equals(proposedFD, new) {
            let kept = try keep(contents(proposedFD), beside: url)
            throw ShadowError.storage("Another edit arrived during recovery. Review the copy at \(kept.path).")
        }
    }

    /// An editor wrote to the original file after it was displaced. Its bytes go back into
    /// place if ShadowCode's version is still untouched; otherwise they are kept beside it.
    private static func putBack(_ theirs: Data, at url: URL, replacing new: Data) throws -> Bool {
        if (try? replace(url, expected: new, with: theirs)) == true { return false }
        let kept = try keep(theirs, beside: url)
        throw ShadowError.storage("Another program saved \(url.lastPathComponent) while ShadowCode was writing it. "
                                  + "Its version is kept at \(kept.path).")
    }

    private static func keep(_ bytes: Data, beside url: URL) throws -> URL {
        let kept = url.deletingLastPathComponent()
            .appendingPathComponent(".\(url.lastPathComponent).shadowcode-kept-\(UUID().uuidString.prefix(8))")
        try bytes.write(to: kept, options: .withoutOverwriting)
        return kept
    }

    private static func isLinked(_ path: URL, as inode: stat) -> Bool {
        var info = stat()
        return lstat(path.path, &info) == 0 && info.st_dev == inode.st_dev
            && info.st_ino == inode.st_ino && info.st_nlink == 1
    }

    /// Size and modification time unchanged since ShadowCode wrote the file. Any write
    /// through a descriptor moves the modification time.
    private static func sameContentStamp(_ path: URL, as inode: stat) -> Bool {
        var info = stat()
        return lstat(path.path, &info) == 0 && info.st_size == inode.st_size
            && info.st_mtimespec.tv_sec == inode.st_mtimespec.tv_sec
            && info.st_mtimespec.tv_nsec == inode.st_mtimespec.tv_nsec
    }

    private static let chunk = 1 << 18

    /// Compares a file's bytes with `data` in fixed-size chunks, without loading the file.
    private static func equals(_ fd: Int32, _ data: Data) -> Bool {
        var info = stat()
        guard fstat(fd, &info) == 0, info.st_size == off_t(data.count) else { return false }
        let buffer = UnsafeMutableRawPointer.allocate(byteCount: chunk, alignment: 16)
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

    private static func contents(_ fd: Int32) -> Data {
        var result = Data()
        var buffer = [UInt8](repeating: 0, count: chunk)
        var offset: off_t = 0
        while true {
            let read = pread(fd, &buffer, buffer.count, offset)
            guard read > 0 else { break }
            result.append(contentsOf: buffer.prefix(read))
            offset += off_t(read)
        }
        return result
    }

    private static func writeAll(_ fd: Int32, _ data: Data) throws {
        try data.withUnsafeBytes { raw in
            var offset = 0
            while offset < raw.count {
                let written = write(fd, raw.baseAddress! + offset, raw.count - offset)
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
