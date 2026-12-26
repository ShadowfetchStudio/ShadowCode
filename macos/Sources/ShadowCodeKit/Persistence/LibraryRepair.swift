import Darwin
import Foundation

/// A selection includes ctime to detect an in-place edit even if the previous
/// modification date is restored. Rollback compares identity alone, since a
/// rename legitimately changes ctime.
struct LibraryFile: Equatable, Sendable {
    let identity: String
    private let revision: String
    let allowsRotation: Bool

    private init(_ info: stat) {
        let created = info.st_birthtimespec, changed = info.st_mtimespec
        revision = "\(info.st_ctimespec.tv_sec):\(info.st_ctimespec.tv_nsec)"
        allowsRotation = info.st_mode & S_IWUSR != 0 && info.st_flags & UInt32(UF_IMMUTABLE | SF_IMMUTABLE) == 0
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
}

/// Keep a new launch from creating an empty library in the middle of a multi-file
/// rename. The mark is never replayed. Even an older or unknown record stops
/// writes until a person can check the whole folder.
struct LibraryRepair {
    static let suffixes = ["-shm", "-wal", "-journal", ""]
    private let marker: URL
    private let record: LibraryFile

    private static func pending(_ url: URL) -> URL { URL(fileURLWithPath: url.path + ".repair-pending") }
    private static let incomplete = ShadowError.unavailable(
        reason: "An earlier library repair may be incomplete.",
        nextStep: "Quit ShadowCode. Keep the entire data folder, including the repair record and damaged files. Restore the whole folder from your backup or contact support before reopening.")

    static func check(_ url: URL) throws {
        var info = stat()
        guard lstat(pending(url).path, &info) != 0, errno == ENOENT else { throw incomplete }
        // A linked folder is supported. Individual database files and journals
        // must remain inside it, including on the first launch before repair.
        for suffix in suffixes { _ = try LibraryFile.at(URL(fileURLWithPath: url.path + suffix)) }
    }

    static func originals(_ url: URL) throws -> [String: String] {
        var files: [String: String] = [:]
        for suffix in suffixes { files[suffix] = try LibraryFile.at(URL(fileURLWithPath: url.path + suffix))?.identity }
        guard files[""] != nil else { throw ShadowError.conflict("The library moved. Quit and reopen ShadowCode.") }
        return files
    }

    init(_ url: URL, damaged: URL) throws {
        try Self.check(url)
        let path = Self.pending(url)
        let file = open(path.path, O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC | O_NOFOLLOW, 0o600)
        guard file >= 0 else { throw ShadowError.storage("Couldn’t start the repair. Check data folder access and free space.") }
        defer { close(file) }
        let data = Data((damaged.lastPathComponent + "\n").utf8)
        let count = data.withUnsafeBytes { write(file, $0.baseAddress, $0.count) }
        let owned = try LibraryFile.opened(file)
        guard try LibraryFile.at(path) == owned else { throw Self.incomplete }
        guard count == data.count, fsync(file) == 0 else {
            unlink(path.path)
            throw ShadowError.storage("Couldn’t save the repair record. Check disk space before trying again.")
        }
        marker = path
        record = owned
    }

    func finish() throws {
        guard try LibraryFile.at(marker) == record, unlink(marker.path) == 0 else { throw Self.incomplete }
    }
}
