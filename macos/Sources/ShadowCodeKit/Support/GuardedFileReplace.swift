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
        let staging = url.deletingLastPathComponent()
            .appendingPathComponent(".\(url.lastPathComponent).shadowcode-\(UUID().uuidString.prefix(8))")
        try new.write(to: staging, options: .withoutOverwriting)
        if let mode = (try? FileManager.default.attributesOfItem(atPath: url.path))?[.posixPermissions] as? NSNumber {
            chmod(staging.path, mode_t(mode.uint16Value))
        }
        guard renamex_np(staging.path, url.path, UInt32(RENAME_SWAP)) == 0 else {
            let code = errno
            switch code {
            case ENOENT:
                // The file was removed or renamed away since it was read.
                unlink(staging.path)
                return false
            case ENOTSUP, EINVAL, EXDEV:
                // A volume without an exchange operation: compare once more and replace.
                guard (try? Data(contentsOf: url)) == expected else { unlink(staging.path); return false }
                guard rename(staging.path, url.path) == 0 else { let failure = errno; unlink(staging.path); throw posix(failure) }
                return true
            default:
                unlink(staging.path)
                throw posix(code)
            }
        }
        // `staging` now holds what `url` held at the moment of the exchange.
        guard (try? Data(contentsOf: staging)) == expected else {
            guard renamex_np(staging.path, url.path, UInt32(RENAME_SWAP)) == 0 else {
                // Keep the other program's save where it is rather than lose it.
                throw ShadowError.storage("Another program saved \(url.lastPathComponent) while ShadowCode was writing it. "
                                          + "Its version is kept at \(staging.path).")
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
