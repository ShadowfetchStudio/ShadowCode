import Foundation
import Testing
@testable import ShadowCodeKit

@Suite struct CrucibleR27Tests {
    @Test func blankGrokResultWaitsForUsableContent() throws {
        let root = temporaryDirectory()
        let drop = root.appendingPathComponent("drop", isDirectory: true)
        let dest = root.appendingPathComponent("dest", isDirectory: true)
        try FileManager.default.createDirectory(at: drop, withIntermediateDirectories: true)
        let marker = #"{"task_id":"t1","nonce":"n1"}"#
        try Data(" \r\n\t".utf8).write(to: drop.appendingPathComponent("result.md"))
        try Data(marker.utf8).write(to: drop.appendingPathComponent("result.json"))
        func collect() -> GrokBotSession.Collected {
            GrokBotSession.collect(folder: drop, taskID: "t1", nonce: "n1", into: dest)
        }
        if case .accepted = collect() { Issue.record("Blank markdown ended the task before its attachment arrived") }

        try Data("report".utf8).write(to: drop.appendingPathComponent("report.txt"))
        guard case .accepted(let result) = collect() else {
            Issue.record("A file-only result should complete the task")
            return
        }
        #expect(result.files.map(\.lastPathComponent) == ["report.txt"])
        #expect(result.markdown.contains("report.txt"))
    }
}
