import Darwin
import Foundation

extension InstalledModel {
    var fileReceiptKey: String { "local_model_file.v1." + id }
}

/// The display text and the action share this snapshot. Nothing outside the kit
/// can mint a confirmation or change its file, model or registration.
public struct ModelDeletion: Sendable {
    public let model: InstalledModel
    public let source: URL?
    public var missing: Bool { file == nil }

    let receipt: String?
    let file: ModelEntry?
    private let folder: String

    static let changed = ShadowError.conflict("The model or its file changed. Check the Models folder and try again.")
    static let inaccessible = ShadowError.unavailable(reason: "Couldn’t remove the model.",
                                                      nextStep: "Check access to ShadowCode’s Models folder and try again.")

    init(model: InstalledModel, directory: Int32, models: URL, receipt: String?) throws {
        self.model = model
        self.receipt = receipt
        folder = try ModelEntry.folderID(directory)
        file = try ModelEntry.read(directory, model.fileName)
        if let file, let receipt, receipt != file.receipt(imported: true) && receipt != file.receipt(imported: false) {
            throw Self.changed
        }
        if let target = file?.link {
            source = URL(fileURLWithPath: target, relativeTo: models).absoluteURL
        } else if let file, receipt == file.receipt(imported: true) {
            // A file imported from its own catalog location has no separate link.
            source = models.appendingPathComponent(model.fileName)
        } else {
            source = nil
        }
    }

    func check(_ directory: Int32) throws {
        guard try ModelEntry.folderID(directory) == folder,
              try ModelEntry.read(directory, model.fileName) == file else { throw Self.changed }
    }
}

/// Never follow an import. The receipt survives relaunch and stores no user path.
/// A rename may change ctime, so compare that separately before taking the item.
struct ModelEntry: Equatable, Sendable {
    let identity: String
    let link: String?
    private let revision: String

    func receipt(imported: Bool) -> String { (imported ? "import " : "download ") + identity }

    private static func identifier(_ info: stat) -> String {
        let birth = info.st_birthtimespec
        return "\(info.st_dev):\(info.st_ino):\(birth.tv_sec):\(birth.tv_nsec)"
    }

    static func folderID(_ directory: Int32) throws -> String {
        var info = stat()
        guard fstat(directory, &info) == 0, info.st_mode & S_IFMT == S_IFDIR else { throw ModelDeletion.inaccessible }
        return identifier(info)
    }

    private init(_ info: stat, link: String?) {
        let modified = info.st_mtimespec, changed = info.st_ctimespec
        let target = link.map { FileHash.sha256(data: Data($0.utf8)) } ?? "file"
        identity = "\(Self.identifier(info)):\(modified.tv_sec):\(modified.tv_nsec):\(info.st_size):\(target)"
        revision = "\(changed.tv_sec):\(changed.tv_nsec)"
        self.link = link
    }

    static func read(_ directory: Int32, _ name: String) throws -> Self? {
        var info = stat()
        guard fstatat(directory, name, &info, AT_SYMLINK_NOFOLLOW) == 0 else {
            if errno == ENOENT { return nil }
            throw ModelDeletion.inaccessible
        }
        guard info.st_nlink == 1 else { throw ModelDeletion.changed }
        if info.st_mode & S_IFMT == S_IFREG { return Self(info, link: nil) }
        guard info.st_mode & S_IFMT == S_IFLNK else { throw ModelDeletion.changed }
        let limit = Int(MAXPATHLEN) + 1
        var buffer = [CChar](repeating: 0, count: limit)
        let count = readlinkat(directory, name, &buffer, limit)
        var after = stat()
        guard count > 0, count < limit, let path = String(bytes: buffer.prefix(count).map { UInt8(bitPattern: $0) }, encoding: .utf8),
              fstatat(directory, name, &after, AT_SYMLINK_NOFOLLOW) == 0,
              identifier(info) == identifier(after) else { throw ModelDeletion.changed }
        return Self(info, link: path)
    }
}

/// Private same-volume holding for one link to publish or one item to remove.
/// Only unlink a verified item inside it. Never replace a late arrival.
struct HeldModel: Sendable {
    enum Action { case remove(ModelEntry), link(URL) }

    private let directory: Int32
    private let folder = ".shadowcode-model-\(UUID().uuidString)"
    private let holding: Int32
    private let name: String
    let original: ModelEntry

    init(directory: Int32, name: String, action: Action) throws {
        self.directory = directory
        self.name = name
        guard mkdirat(directory, folder, 0o700) == 0 else { throw ModelDeletion.inaccessible }
        holding = openat(directory, folder, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
        guard holding >= 0 else { throw ModelDeletion.inaccessible }
        do {
            switch action {
            case .remove(let entry):
                guard renameatx_np(directory, name, holding, name, UInt32(RENAME_EXCL)) == 0 else {
                    throw ModelDeletion.inaccessible
                }
                original = entry
            case .link(let source):
                guard symlinkat(source.path, holding, name) == 0 else {
                    throw ShadowError.storage("Couldn’t link the model. Check access to the Models folder and try again.")
                }
                guard let entry = try ModelEntry.read(holding, name), entry.link == source.path else {
                    throw ModelDeletion.changed
                }
                original = entry
            }
        } catch {
            Self.finish(directory, folder, holding)
            throw error
        }
    }

    func publish() throws {
        try verify()
        guard renameatx_np(holding, name, directory, name, UInt32(RENAME_EXCL)) == 0 else {
            if errno == EEXIST {
                throw ShadowError.conflict("An item named \(name) already exists in Models. Keep it or move it aside before importing another copy.")
            }
            throw ShadowError.storage("Couldn’t link the model. Check access to the Models folder and try again.")
        }
    }

    func verify() throws {
        guard try ModelEntry.read(holding, name)?.identity == original.identity else { throw ModelDeletion.changed }
    }

    func discard() throws {
        try verify()
        guard unlinkat(holding, name, 0) == 0 else { throw ModelDeletion.inaccessible }
    }

    func restore() throws {
        guard renameatx_np(holding, name, directory, name, UInt32(RENAME_EXCL)) == 0 else {
            throw ShadowError.storage("Couldn’t restore the model without risking another file. Keep both items and check Models/\(folder).")
        }
    }

    func finish() { Self.finish(directory, folder, holding) }

    private static func finish(_ directory: Int32, _ folder: String, _ holding: Int32) {
        defer { close(holding) }
        var found = stat(), opened = stat()
        guard fstat(holding, &opened) == 0, fstatat(directory, folder, &found, AT_SYMLINK_NOFOLLOW) == 0,
              found.st_dev == opened.st_dev, found.st_ino == opened.st_ino else { return }
        unlinkat(directory, folder, AT_REMOVEDIR)
    }
}
