import Darwin
import Foundation
import Testing
@testable import ShadowCodeKit

@Suite struct GuardedSaveTests {
    private func fixture(_ action: (URL, Data, Data) throws -> Void) throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: root) }
        let file = root.appendingPathComponent("scene.txt")
        let before = Data("first".utf8)
        try before.write(to: file)
        try action(file, before, Data("second".utf8))
        #expect(try !FileManager.default.contentsOfDirectory(atPath: root.path).contains { $0.contains(".shadowcode-") })
    }

    @Test func writerHoldingAnExclusiveLockKeepsItsEdit() throws {
        try fixture { url, before, after in
            let fd = open(url.path, O_RDWR | O_EXLOCK | O_NONBLOCK)
            try #require(fd >= 0)
            defer { close(fd) }
            #expect(try !GuardedFileReplace.replace(url, expected: before, with: after))
            let changed = Data("third".utf8)
            try changed.withUnsafeBytes { raw in
                try #require(pwrite(fd, raw.baseAddress, raw.count, 0) == raw.count)
            }
            #expect(try Data(contentsOf: url) == changed)
        }
    }

    @Test func preserveFileLinksRatherThanSplittingTheirContents() throws {
        try fixture { url, before, after in
            let alias = url.appendingPathExtension("linked")
            try FileManager.default.linkItem(at: url, to: alias)
            #expect(try !GuardedFileReplace.replace(url, expected: before, with: after))
            #expect(try Data(contentsOf: url) == Data(contentsOf: alias))
        }
    }

    @Test func staleSaveDoesNotChangePermissionsOrBytes() throws {
        try fixture { url, before, after in
            try #require(chmod(url.path, 0o600) == 0)
            #expect(try !GuardedFileReplace.replace(url, expected: after, with: before))
            #expect(try GuardedFileReplace.replace(url, expected: before, with: after))
            #expect(try Data(contentsOf: url) == after)
            let attrs = try FileManager.default.attributesOfItem(atPath: url.path)
            #expect((attrs[.posixPermissions] as? NSNumber)?.intValue == 0o600)
        }
    }
}
