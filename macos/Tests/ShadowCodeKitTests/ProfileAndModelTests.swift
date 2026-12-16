import AppKit
import Foundation
import Testing
@testable import ShadowCodeKit

@Suite(.serialized) struct ProfileAndModelTests {
    struct Setup {
        let c: Coordinator
        let room: Room
        let agent: AgentRecord
        let project: URL
        let root: URL
    }

    func make() async throws -> Setup {
        let root = temporaryDirectory()
        let project = root.appendingPathComponent("project")
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        let c = try Coordinator(paths: AppPaths(root: root.appendingPathComponent("data")), secrets: MemorySecretStore(),
                                home: root, llamaServer: Fixtures.fakeLlama, adapters: [.hermes: FakeACPAdapter()])
        try await c.bootstrap()
        let workspace = try await c.addWorkspace(name: "Project", folder: project)
        let agent = AgentRecord(kind: .hermes, name: "Fake", executablePath: Fixtures.fakeAgent.path, modelID: nil, state: .connected,
                                lastCheckAt: nil, lastCheckSummary: "")
        try await c.store.save(agent)
        let room = try await c.createRoom(workspaceID: workspace.id, title: "Room", agentIDs: [agent.id])
        return Setup(c: c, room: room, agent: agent, project: project, root: root)
    }

    @Test func anUnansweredApprovalExpiresAndTheAgentIsToldNo() async throws {
        let s = try await make()
        await s.c.setApprovalExpiryOverride(.milliseconds(600))
        let task = try #require(try await s.c.send("EDIT note.txt", roomID: s.room.id).first)
        #expect(try await eventually { !(try await s.c.approvals(roomID: s.room.id, pendingOnly: true)).isEmpty })
        let pending = try #require(try await s.c.approvals(roomID: s.room.id).first)
        #expect(pending.expiresAt != nil)
        #expect(try await eventually { try await s.c.tasks(roomID: s.room.id).first { $0.id == task.id }?.state == .succeeded })
        #expect(try await s.c.approvals(roomID: s.room.id).first?.state == .expired)
        #expect(try await s.c.messages(roomID: s.room.id).last?.body == "denied")
        #expect(!FileManager.default.fileExists(atPath: s.project.appendingPathComponent("note.txt").path))
        // Answering after it expired is refused.
        await #expect(throws: ShadowError.self) {
            try await s.c.decide(approvalID: pending.id, optionID: try #require(pending.options.first { $0.allows }).id)
        }
        await s.c.shutdown()
    }

    @Test func readOnlyAgentsAreDeniedAutomaticallyAndItIsRecorded() async throws {
        let s = try await make()
        var profile = s.agent
        profile.autonomy = .readOnly
        profile.role = "Reviewer"
        profile.instructions = "Never edit."
        let saved = try await s.c.updateAgent(profile)
        #expect(saved.autonomy == .readOnly && saved.role == "Reviewer")
        try await s.c.send("EDIT note.txt", roomID: s.room.id)
        #expect(try await eventually { try await s.c.tasks(roomID: s.room.id).allSatisfy(\.state.isTerminal) })
        let approval = try #require(try await s.c.approvals(roomID: s.room.id).first)
        #expect(approval.state == .denied)
        #expect(try await s.c.messages(roomID: s.room.id).last?.body.contains("denied") == true)
        #expect(!FileManager.default.fileExists(atPath: s.project.appendingPathComponent("note.txt").path))
        #expect(try await s.c.activityLog().contains { $0.text.contains("read only") })
        await s.c.shutdown()
    }

    /// A request that offers only "Allow" (no refusal): a read-only agent's is refused
    /// automatically, and anyone else's can be denied from the card. Before, Deny did nothing
    /// and the read-only agent's request was shown as a card.
    @Test func aRequestWithoutARefusalCanStillBeRefused() async throws {
        let s = try await make()
        var profile = s.agent
        profile.autonomy = .readOnly
        try await s.c.updateAgent(profile)
        try await s.c.send("ALLOWONLY ro.txt", roomID: s.room.id)
        #expect(try await eventually { try await s.c.tasks(roomID: s.room.id).allSatisfy(\.state.isTerminal) })
        #expect(try await s.c.approvals(roomID: s.room.id).first?.state == .denied)
        #expect(try await s.c.messages(roomID: s.room.id).last?.body == "denied:cancelled")
        profile.autonomy = .supervised
        try await s.c.updateAgent(profile)
        try await s.c.send("ALLOWONLY asked.txt", roomID: s.room.id)
        #expect(try await eventually { try await s.c.approvals(roomID: s.room.id, pendingOnly: true).count == 1 })
        let card = try #require(try await s.c.approvals(roomID: s.room.id, pendingOnly: true).first)
        let deny = try #require(card.options.first { !$0.allows })
        try await s.c.decide(approvalID: card.id, optionID: deny.id)
        #expect(try await eventually { try await s.c.tasks(roomID: s.room.id).allSatisfy(\.state.isTerminal) })
        #expect(try await s.c.messages(roomID: s.room.id).last?.body == "denied:cancelled")
        for name in ["ro.txt", "asked.txt"] { #expect(!FileManager.default.fileExists(atPath: s.project.appendingPathComponent(name).path)) }
        await s.c.shutdown()
    }

    @Test func profileValidationAndInstructionsReachTheNextSession() async throws {
        let s = try await make()
        var bad = s.agent
        bad.name = ""
        await #expect(throws: ShadowError.self) { try await s.c.updateAgent(bad) }
        var profile = s.agent
        profile.instructions = "Answer like a pirate."
        profile.accent = "teal"
        try await s.c.updateAgent(profile)
        try await s.c.send("hello", roomID: s.room.id)
        #expect(try await eventually { try await s.c.tasks(roomID: s.room.id).allSatisfy(\.state.isTerminal) })
        #expect(try await s.c.messages(roomID: s.room.id).last?.body.contains("Answer like a pirate.") == true)
        #expect(try await s.c.agents().first?.accent == "teal")
        profile.accent = "not-a-colour"
        #expect(try await s.c.updateAgent(profile).accent == nil)
        await s.c.shutdown()
    }

    @Test func avatarIsAPrivateNormalizedCopyAndTheSourceIsUntouched() async throws {
        let s = try await make()
        let source = s.root.appendingPathComponent("me.png")
        let image = NSImage(size: NSSize(width: 300, height: 200), flipped: false) { rect in
            NSColor.systemTeal.setFill(); rect.fill(); return true
        }
        let tiff = try #require(image.tiffRepresentation)
        let png = try #require(NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]))
        try png.write(to: source)
        let before = try Data(contentsOf: source)
        let updated = try await s.c.setAvatar(agentID: s.agent.id, from: source)
        let ref = try #require(updated.avatarRef)
        let copy = s.c.paths.root.appendingPathComponent(ref)
        let rep = try #require(NSBitmapImageRep(data: try Data(contentsOf: copy)))
        #expect(rep.pixelsWide == 512 && rep.pixelsHigh == 512)
        #expect(try Data(contentsOf: source) == before)
        // A file that isn't a picture is refused with a reason.
        let text = s.root.appendingPathComponent("notes.txt")
        try Data("hello".utf8).write(to: text)
        await #expect(throws: ShadowError.self) { try await s.c.setAvatar(agentID: s.agent.id, from: text) }
        try await s.c.resetAvatar(agentID: s.agent.id)
        #expect(try await s.c.agents().first?.avatarRef == nil)
        #expect(!FileManager.default.fileExists(atPath: copy.path))
        await s.c.shutdown()
    }

    @Test func malformedModelSettingsPreserveTheLastValidBudget() async throws {
        let s = try await make()
        let previous = await s.c.memoryBudget()
        for invalid in ["nan", "inf", "1e300", "-1"] {
            try await s.c.store.setSetting("models.memory_budget_gb", invalid)
            try await s.c.store.setSetting("models.idle_minutes", String(Int.max))
            await s.c.applyModelSettings()
            #expect(await s.c.memoryBudget() == previous)
        }
        await s.c.shutdown()
    }

    @Test func benchmarkIsMeasuredAndStoredWithItsSettings() async throws {
        let s = try await make()
        var entry = ModelCatalog.qwen3_4b
        let file = temporaryDirectory().appendingPathComponent(entry.fileName)
        try Data("GGUF test weights".utf8).write(to: file)
        entry.sha256 = try FileHash.sha256(file)
        entry.sizeBytes = 17
        try await s.c.importModel(entry, from: file)
        // The fake server uses a tiny fixture. Exercise both policy outcomes
        // explicitly, including on CI hosts with no default model allowance.
        try await s.c.store.setSetting("models.memory_budget_gb", "0")
        await s.c.applyModelSettings()
        await #expect(throws: ShadowError.self) { try await s.c.benchmark(entry.id) }
        try await s.c.store.setSetting("models.memory_budget_gb", "16")
        await s.c.applyModelSettings()
        let first = try await s.c.benchmark(entry.id)
        #expect(first.timingSource == "llama-server")
        #expect(first.promptTokens == 412 && first.generatedTokens == 64)
        #expect(first.generatedTokensPerSecond == 16 && first.promptTokensPerSecond == 206)
        #expect(first.loadSeconds != nil) // it had to load
        #expect(first.settings.contains("KV cache q8_0") && !first.hardware.isEmpty)
        let second = try await s.c.benchmark(entry.id)
        #expect(second.loadSeconds == nil) // already loaded
        #expect(try await s.c.benchmarks(modelID: entry.id).count == 2)
        try await s.c.unloadModel()
        #expect(await s.c.modelStatus() == .stopped)
        try await s.c.loadModel(entry.id)
        if case .ready = await s.c.modelStatus() {} else { Issue.record("not loaded") }
        await s.c.shutdown()
    }
}
