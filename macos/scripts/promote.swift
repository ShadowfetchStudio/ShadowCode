// Publish a staged app without a missing-path interval or a directory merge.
// Keep both directories on the same filesystem. Never fall back to copying.
import Darwin
import Foundation
import CryptoKit

func directory(_ path: String) -> Bool {
    var info = stat()
    return lstat(path, &info) == 0 && (info.st_mode & S_IFMT) == S_IFDIR
}

func regularFile(_ path: String) -> Bool {
    var info = stat()
    return lstat(path, &info) == 0 && (info.st_mode & S_IFMT) == S_IFREG && info.st_size > 0
}

func metadata(_ path: String) throws -> [String: Any] {
    let contents = path + "/Contents"
    let file = contents + "/Info.plist"
    guard directory(path), directory(contents), regularFile(file) else { throw POSIXError(.EINVAL) }
    let data = try Data(contentsOf: URL(fileURLWithPath: file))
    guard let info = try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
    else { throw POSIXError(.EINVAL) }
    return info
}

// Both callers have already checked the signature. Compare the receipt to the private
// staged copy, never a second read of the public app which can change concurrently.
func verifyReceipt(_ app: String, _ receipt: String, _ id: String) throws {
    let info = try metadata(app)
    let name = URL(fileURLWithPath: app).deletingPathExtension().lastPathComponent
    guard regularFile(receipt), info["CFBundleIdentifier"] as? String == id,
          info["CFBundleExecutable"] as? String == "ShadowCode",
          let build = info["CFBundleVersion"] as? String, (Int(build) ?? 0) > 0,
          let commit = info["ShadowCodeCommit"] as? String, [40, 64].contains(commit.count),
          commit.allSatisfy({ $0.isHexDigit }),
          let dirty = info["ShadowCodeUncommittedChanges"] as? String, ["yes", "no"].contains(dirty)
    else { throw POSIXError(.EINVAL) }
    var fields = [String: String]()
    let lines = try String(contentsOfFile: receipt, encoding: .utf8).split(separator: "\n")
    let metadata = lines.dropLast(3).joined(separator: "\n") + "\n"
    let metadataHash = SHA256.hash(data: Data(metadata.utf8)).map { String(format: "%02x", $0) }.joined()
    guard info["ShadowCodeMetadataSHA256"] as? String == metadataHash else { throw POSIXError(.EINVAL) }
    for line in lines {
        let pair = line.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
        guard pair.count == 2, !pair[0].isEmpty,
              fields.updateValue(String(pair[1]), forKey: String(pair[0])) == nil
        else { throw POSIXError(.EINVAL) }
    }
    guard fields["app"] == "\(name) build \(build)", fields["commit"] == commit,
          fields["uncommitted_changes"] == dirty,
          fields.keys.filter({ $0.hasPrefix("signed_sha256_") }).count == 3
    else { throw POSIXError(.EINVAL) }
    for path in ["MacOS/ShadowCode", "Helpers/llama-server", "Helpers/shadowcode-watchdog"] {
        let file = URL(fileURLWithPath: app + "/Contents/" + path)
        guard directory(file.deletingLastPathComponent().path), regularFile(file.path),
              access(file.path, X_OK) == 0 else { throw POSIXError(.EINVAL) }
        let data = try Data(contentsOf: file, options: .mappedIfSafe)
        let digest = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        guard fields["signed_sha256_" + file.lastPathComponent] == digest else { throw POSIXError(.EINVAL) }
    }
}

// Return true if an old app is now at the staging path.
@discardableResult
func promote(_ staged: String, _ destination: String) throws -> Bool {
    guard directory(staged) else { throw POSIXError(.ENOTDIR) }
    func identifier(_ path: String, stagedBundle: Bool = false) throws -> String {
        let contents = path + "/Contents"
        let info = try metadata(path)
        guard let id = info["CFBundleIdentifier"] as? String, !id.isEmpty else {
            throw POSIXError(.EINVAL)
        }
        // A matching plist alone cannot establish that staging completed.
        if stagedBundle {
            let macOS = contents + "/MacOS"
            guard let name = info["CFBundleExecutable"] as? String,
                  !name.isEmpty, !name.contains("/"), !name.utf8.contains(0),
                  directory(macOS), regularFile(macOS + "/" + name),
                  access(macOS + "/" + name, X_OK) == 0 else { throw POSIXError(.EINVAL) }
        }
        return id
    }
    let id = try identifier(staged, stagedBundle: true)
    if renamex_np(staged, destination, UInt32(RENAME_EXCL)) == 0 { return false }
    guard errno == EEXIST else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
    guard directory(destination) else { throw POSIXError(.ENOTDIR) }
    guard try identifier(destination) == id else { throw POSIXError(.EINVAL) }
    if renamex_np(staged, destination, UInt32(RENAME_SWAP)) != 0 {
        throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
    }
    return true
}

func moveExclusive(_ source: String, _ target: String) throws {
    guard renamex_np(source, target, UInt32(RENAME_EXCL)) == 0 else {
        throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
    }
}

// Two flat paths cannot change atomically. Retire the receipt first and publish it
// last. A killed publisher leaves either a complete pair or no eligible receipt.
func publish(_ staged: String, _ destination: String, _ receipt: String, _ target: String,
             commitReceipt: (String, String) throws -> Void = moveExclusive) throws {
    // Never unlink the lock file. All publishers must lock the same inode. The
    // kernel releases O_EXLOCK on process exit, including an unhandled signal.
    let app = URL(fileURLWithPath: destination)
    let lock = app.deletingLastPathComponent().appendingPathComponent("." + app.lastPathComponent + ".lock")
    let fd = open(lock.path, O_CREAT | O_RDWR | O_NOFOLLOW | O_NONBLOCK | O_EXLOCK, 0o600)
    guard fd >= 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
    defer { close(fd) }
    var info = stat()
    guard fstat(fd, &info) == 0, info.st_mode & S_IFMT == S_IFREG,
          regularFile(receipt) else { throw POSIXError(.EINVAL) }
    let backup = receipt + ".previous"
    let hadReceipt = lstat(target, &info) == 0
    if hadReceipt {
        guard info.st_mode & S_IFMT == S_IFREG else { throw POSIXError(.EINVAL) }
        try moveExclusive(target, backup)
    } else if errno != ENOENT {
        throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
    }
    var replaced: Bool?
    do {
        replaced = try promote(staged, destination)
        try commitReceipt(receipt, target)
    } catch {
        // Never restore the old receipt unless the old app is back in place.
        if let replaced {
            if replaced {
                guard renamex_np(staged, destination, UInt32(RENAME_SWAP)) == 0 else {
                    throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
                }
            } else {
                try moveExclusive(destination, staged)
            }
        }
        if hadReceipt { try moveExclusive(backup, target) }
        throw error
    }
}

func regression() throws {
    let fs = FileManager.default
    // Run the exchange on the chosen test volume, just like the Swift suites.
    let base = ProcessInfo.processInfo.environment["TMPDIR"].map { URL(fileURLWithPath: $0, isDirectory: true) }
        ?? fs.temporaryDirectory
    let root = base.appendingPathComponent(UUID().uuidString)
    try fs.createDirectory(at: root, withIntermediateDirectories: false)
    defer { try? fs.removeItem(at: root) }
    let a = root.path + "/stage.app", b = root.path + "/product.app"
    try fs.createDirectory(atPath: a + "/old", withIntermediateDirectories: true)
    func fixture(_ id: String, executable: String = "app") throws {
        try fs.createDirectory(atPath: a + "/Contents", withIntermediateDirectories: true)
        let data = try PropertyListSerialization.data(fromPropertyList: ["CFBundleIdentifier": id, "CFBundleExecutable": executable], format: .xml, options: 0)
        try data.write(to: URL(fileURLWithPath: a + "/Contents/Info.plist"))
    }
    func writeExecutable() throws {
        try fs.createDirectory(atPath: a + "/Contents/MacOS", withIntermediateDirectories: true)
        let file = a + "/Contents/MacOS/app"
        try Data("#!/bin/sh\n".utf8).write(to: URL(fileURLWithPath: file))
        try fs.setAttributes([.posixPermissions: 0o755], ofItemAtPath: file)
    }
    try fixture("test.app")
    try writeExecutable()
    try promote(a, b)
    do { try promote(a, b); fatalError("Missing stage accepted") }
    catch POSIXError.ENOTDIR {}
    try fs.createDirectory(atPath: a + "/new", withIntermediateDirectories: true)
    try fixture("test.app")
    func rejectIncomplete() throws {
        do { try promote(a, b); fatalError("Invalid stage accepted") }
        catch POSIXError.EINVAL {}
        precondition(fs.fileExists(atPath: b + "/old"))
    }
    try rejectIncomplete()
    try writeExecutable()
    let file = a + "/Contents/MacOS/app"
    try fs.setAttributes([.posixPermissions: 0o644], ofItemAtPath: file)
    try rejectIncomplete()
    try writeExecutable()
    try Data().write(to: URL(fileURLWithPath: file))
    try rejectIncomplete()
    try fs.removeItem(atPath: file)
    try fs.createSymbolicLink(atPath: file, withDestinationPath: b + "/Contents/MacOS/app")
    try rejectIncomplete()
    try fs.removeItem(atPath: file)
    try writeExecutable()
    try fixture("test.app", executable: "../MacOS/app")
    try rejectIncomplete()
    try fixture("other.app")
    do { try promote(a, b); fatalError("Wrong identity accepted") }
    catch POSIXError.EINVAL {}
    try fixture("test.app")
    for i in 0..<1000 {
        try promote(a, b)
        precondition(fs.fileExists(atPath: b + "/new") == (i % 2 == 0))
        precondition(fs.fileExists(atPath: b + "/old") == (i % 2 == 1))
    }
    let link = root.path + "/link"
    try fs.createSymbolicLink(atPath: link, withDestinationPath: b)
    do { try promote(a, link); fatalError("Symlink accepted") }
    catch POSIXError.ENOTDIR {}
    let receipt = root.path + "/staged.txt", target = root.path + "/published.txt"
    try Data("old".utf8).write(to: URL(fileURLWithPath: target))
    try Data("new".utf8).write(to: URL(fileURLWithPath: receipt))
    func priorPair() {
        precondition(fs.fileExists(atPath: b + "/old"))
        precondition(fs.contents(atPath: target) == Data("old".utf8))
    }
    try fixture("other.app")
    do { try publish(a, b, receipt, target); fatalError("Wrong pair accepted") }
    catch POSIXError.EINVAL {}
    priorPair()
    try fixture("test.app")
    do {
        try publish(a, b, receipt, target) { _, path in
            // The state visible if interrupted between the app and receipt renames.
            precondition(fs.fileExists(atPath: b + "/new") && !fs.fileExists(atPath: path))
            throw POSIXError(.EINTR)
        }
        fatalError("Receipt interruption ignored")
    } catch POSIXError.EINTR {}
    priorPair()
    let first = root.path + "/first.app", firstReceipt = root.path + "/first.txt"
    do {
        try publish(a, first, receipt, firstReceipt) { _, path in
            try moveExclusive(receipt + ".missing", path)
        }
        fatalError("Receipt rename failure ignored")
    } catch POSIXError.ENOENT {}
    precondition(!fs.fileExists(atPath: first) && !fs.fileExists(atPath: firstReceipt))
    try publish(a, b, receipt, target)
    precondition(fs.fileExists(atPath: b + "/new") && fs.contents(atPath: target) == Data("new".utf8))
    print("Receipt rollback, interruption window, first publication failure and replacement passed")
    print("First publish, incomplete bundle rejection, missing stage, identity mismatch, 1000 swaps and symlink refusal passed")
}

let args = CommandLine.arguments
if args.count == 2 && args[1] == "--test" {
    try regression()
} else if args.count == 7 && args[1] == "--build" {
    do {
        try verifyReceipt(args[2], args[4], args[6])
        try publish(args[2], args[3], args[4], args[5])
    } catch { fputs("Cannot publish app and receipt: \(error)\n", stderr); exit(1) }
} else if args.count == 5 && args[1] == "--verify" {
    do { try verifyReceipt(args[2], args[3], args[4]) }
    catch { fputs("Invalid or mismatched build receipt. Rebuild the app. \(error)\n", stderr); exit(1) }
} else if args.count == 3 {
    do { try promote(args[1], args[2]) }
    catch { fputs("Cannot publish staged app: \(error)\n", stderr); exit(1) }
} else {
    fputs("Usage: swift promote.swift APP DEST | --build APP DEST RECEIPT TARGET ID | --verify APP RECEIPT ID | --test\n", stderr)
    exit(2)
}
