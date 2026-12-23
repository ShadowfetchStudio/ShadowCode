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

    /// Throws when another copy has the library open. Nil on a drive that can't lock (some
    /// network drives): the library opens there without this protection, as it always did.
    static func take(_ library: URL, lock: (Int32) -> Int32 = { flock($0, LOCK_EX | LOCK_NB) }) throws -> LibraryLock? {
        try FileManager.default.createDirectory(at: library, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        // Links are followed: the library may be a link to a folder on another drive.
        let folder = open(library.path, O_RDONLY | O_DIRECTORY | O_CLOEXEC)
        guard folder >= 0 else { return nil }
        var result: Int32
        repeat { result = lock(folder) } while result != 0 && errno == EINTR
        if result == 0 { return LibraryLock(folder: folder) }
        let problem = errno
        close(folder)
        guard problem == EWOULDBLOCK else {
            Log("library").error("lock_unavailable", String(cString: strerror(problem)))
            return nil
        }
        throw ShadowError.unavailable(
            reason: "ShadowCode is already open with this library.",
            nextStep: "Look for it in the Dock or the menu bar. To use this copy instead, quit the other one first, then open this one again.")
    }
}
