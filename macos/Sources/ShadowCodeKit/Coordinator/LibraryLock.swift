import Darwin
import Foundation

/// Keeps a library to one open copy of ShadowCode (SC-092).
///
/// A copy that starts takes any work it finds in progress for the leftovers of a crash: it
/// marks running tasks as failed and lets waiting approvals expire. When it quits, it stops
/// the library's agents. So a copy must not open a library that another copy has open.
///
/// The lock is on the library folder itself, so nothing is written for it. macOS lets go of it
/// when the process ends, also after a crash or a force quit, so a lock never outlives the copy
/// that took it. It is opened close-on-exec: agents and other helpers never hold it.
final class LibraryLock: Sendable {
    private let folder: Int32

    private init(folder: Int32) { self.folder = folder }

    deinit { close(folder) }

    /// Only a drive that explicitly lacks flock support can open without protection.
    /// Failure to open the directory tells us nothing about its locking capabilities.
    static func take(_ library: URL,
                     openFolder: (String) -> Int32 = { open($0, O_RDONLY | O_DIRECTORY | O_CLOEXEC) },
                     lock: (Int32) -> Int32 = { flock($0, LOCK_EX | LOCK_NB) }) throws -> LibraryLock? {
        try FileManager.default.createDirectory(at: library, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        // Links are followed: the library may be a link to a folder on another drive.
        var folder: Int32
        repeat { folder = openFolder(library.path) } while folder < 0 && errno == EINTR
        guard folder >= 0 else { throw unavailable(errno) }
        var result: Int32
        repeat { result = lock(folder) } while result != 0 && errno == EINTR
        if result == 0 { return LibraryLock(folder: folder) }
        let problem = errno
        close(folder)
        if [ENOTSUP, EOPNOTSUPP, ENOSYS].contains(problem) {
            Log("library").error("lock_unsupported", String(cString: strerror(problem)))
            return nil
        }
        // Even temporary lock exhaustion (ENOLCK) can leave another writer active.
        guard problem == EWOULDBLOCK else { throw unavailable(problem) }
        throw ShadowError.unavailable(
            reason: "ShadowCode is already open with this library.",
            nextStep: "Look for it in the Dock or the menu bar. To use this copy instead, quit the other one first, then open this one again.")
    }

    /// Repair moves the original files. It requires positive ownership even
    /// when the drive allows a normal launch without a lock.
    static func forRepair(_ folder: URL, acquire: (URL) throws -> LibraryLock? = { try take($0) }) throws -> LibraryLock {
        guard let owner = try acquire(folder) else {
            throw ShadowError.unavailable(
                reason: "This drive cannot lock the library for repair.",
                nextStep: "Quit all copies of ShadowCode. Keep the original folder intact and copy the whole folder to a local drive that supports locking.")
        }
        return owner
    }

    private static func unavailable(_ problem: Int32) -> ShadowError {
        Log("library").error("lock_unavailable", String(cString: strerror(problem)))
        return .unavailable(
            reason: "ShadowCode couldn’t lock the library.",
            nextStep: "Quit other copies of ShadowCode. Check the drive connection and data folder permissions, then reopen ShadowCode.")
    }
}
