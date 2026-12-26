import CryptoKit
import Darwin
import Foundation

/// Selection compares ctime too. A rename can change it, so across a move
/// compare the original file identity and a fresh digest of its bytes.
struct LibraryFile: Equatable, Sendable {
    let identity: String
    private let revision: String
    let allowsRotation: Bool
    let empty: Bool

    private init(_ info: stat) {
        let created = info.st_birthtimespec, changed = info.st_mtimespec
        revision = "\(info.st_ctimespec.tv_sec):\(info.st_ctimespec.tv_nsec)"
        allowsRotation = info.st_mode & S_IWUSR != 0 && info.st_flags & UInt32(UF_IMMUTABLE | SF_IMMUTABLE) == 0
        empty = info.st_size == 0
        identity = "\(info.st_dev):\(info.st_ino):\(created.tv_sec):\(created.tv_nsec):\(changed.tv_sec):\(changed.tv_nsec):\(info.st_size)"
    }

    static func at(_ url: URL) throws -> LibraryFile? {
        var info = stat()
        if lstat(url.path, &info) != 0 {
            if errno == ENOENT { return nil }
            throw ShadowError.storage("Couldn’t inspect \(url.lastPathComponent). Check access to the data folder.")
        }
        guard info.st_mode & S_IFMT == S_IFREG, info.st_nlink == 1 else {
            throw ShadowError.storage("Keep the library together. \(url.lastPathComponent) must be a regular file without links.")
        }
        return LibraryFile(info)
    }

    static func opened(_ descriptor: Int32) throws -> LibraryFile {
        var info = stat()
        guard fstat(descriptor, &info) == 0, info.st_mode & S_IFMT == S_IFREG, info.st_nlink == 1 else {
            throw ShadowError.storage("Couldn’t verify a file during library repair.")
        }
        return LibraryFile(info)
    }

    func fingerprint(at url: URL) throws -> String {
        identity + "\n" + (try digest(at: url))
    }

    func digest(at url: URL) throws -> String {
        let descriptor = open(url.path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
        guard descriptor >= 0 else { throw ShadowError.storage("Couldn’t read the library. Check data folder access.") }
        defer { close(descriptor) }
        let value = try digest(descriptor)
        guard try Self.at(url) == self else { throw LibraryRepair.changed }
        return value
    }

    func digest(_ descriptor: Int32) throws -> String {
        guard try Self.opened(descriptor) == self else { throw LibraryRepair.changed }
        let reader = FileHandle(fileDescriptor: descriptor, closeOnDealloc: false)
        try reader.seek(toOffset: 0)
        var hash = SHA256()
        while try autoreleasepool(invoking: {
            guard let data = try reader.read(upToCount: 1 << 20), !data.isEmpty else { return false }
            hash.update(data: data)
            return true
        }) {}
        guard try Self.opened(descriptor) == self else { throw LibraryRepair.changed }
        return hash.finalize().map { String(format: "%02x", $0) }.joined()
    }
}

/// Keep a new launch from creating an empty library in the middle of a multi-file
/// rename. The mark is never replayed. Even an older or unknown record stops
/// writes until a person can check the whole folder.
struct LibraryRepair {
    static let suffixes = ["-shm", "-wal", "-journal", ""]
    private let marker: URL
    private let record: LibraryFile

    private static func pending(_ url: URL) -> URL { URL(fileURLWithPath: url.path + ".repair-pending") }
    static let changed = ShadowError.conflict("The library changed during repair. Quit and reopen ShadowCode.")
    static let instructions = "Quit ShadowCode. Keep the entire data folder, including the repair record and damaged files. Restore the whole folder from your backup or contact support before reopening."
    private static let incomplete = ShadowError.incompleteRepair("A library repair may be incomplete.")

    @discardableResult
    static func check(_ url: URL) throws -> [String: LibraryFile] {
        var info = stat()
        guard lstat(pending(url).path, &info) != 0, errno == ENOENT else { throw incomplete }
        // A linked folder is supported. Individual database files and journals
        // must remain inside it, including on the first launch before repair.
        let found = try files(url)
        if found.keys.contains(where: { !$0.isEmpty }), found[""]?.empty != false {
            throw ShadowError.unavailable(
                reason: "The library is missing or empty, but related database files remain.",
                nextStep: "Quit ShadowCode. Keep the entire data folder. Restore the whole folder from your backup or contact support before reopening.")
        }
        return found
    }

    static func files(_ url: URL) throws -> [String: LibraryFile] {
        var files: [String: LibraryFile] = [:]
        for suffix in suffixes { files[suffix] = try LibraryFile.at(URL(fileURLWithPath: url.path + suffix)) }
        return files
    }

    /// The second listing catches a companion that appeared during hashing.
    static func fingerprints(_ url: URL) throws -> [String: String] {
        let before = try files(url)
        var values: [String: String] = [:]
        for (suffix, file) in before {
            values[suffix] = try file.fingerprint(at: URL(fileURLWithPath: url.path + suffix))
        }
        guard try files(url) == before else { throw changed }
        return values
    }

    init(_ url: URL, damaged: URL) throws {
        try Self.check(url)
        let path = Self.pending(url)
        let file = open(path.path, O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC | O_NOFOLLOW, 0o600)
        guard file >= 0 else {
            if errno == EEXIST { throw Self.incomplete }
            throw ShadowError.storage("Couldn’t start the repair. Check data folder access and free space.")
        }
        defer { close(file) }
        let data = Data((damaged.lastPathComponent + "\n").utf8)
        let count = data.withUnsafeBytes { write(file, $0.baseAddress, $0.count) }
        guard let owned = try? LibraryFile.opened(file), (try? LibraryFile.at(path)) == owned else { throw Self.incomplete }
        guard count == data.count, fsync(file) == 0 else {
            guard (try? LibraryFile.at(path)) == owned, unlink(path.path) == 0 else { throw Self.incomplete }
            throw ShadowError.storage("Couldn’t save the repair record. Check disk space before trying again.")
        }
        marker = path
        record = owned
    }

    func finish() throws {
        guard (try? LibraryFile.at(marker)) == record, unlink(marker.path) == 0 else { throw Self.incomplete }
    }
}
