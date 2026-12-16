import Foundation
import PDFKit
import Testing
@testable import ShadowCodeKit

/// ShadowCode's tools (D31) with the real Hermes Agent and the real model. Same opt-in
/// variables as LiveHermesTests. The page fetched is the loopback fixture (the toolbox is
/// told to allow only its port), so nothing leaves this Mac.
@Suite(.serialized, .enabled(if: LiveEnvironment.available)) struct LiveHermesActionsTests {
    @Test(.timeLimit(.minutes(20))) func hermesMakesADocumentAndReadsAPageThroughCards() async throws {
        let environment = ProcessInfo.processInfo.environment
        let root = URL(fileURLWithPath: environment["SHADOWCODE_LIVE_DATA"] ?? temporaryDirectory().path)
            .appendingPathComponent("live-actions-\(UUID().uuidString.prefix(6))")
        let project = root.appendingPathComponent("project")
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        let web = try FakeWeb()
        let base = web.base
        let data = root.appendingPathComponent("data")
        let coordinator = try Coordinator(paths: AppPaths(root: data), secrets: MemorySecretStore(), home: root,
                                          llamaServer: URL(fileURLWithPath: environment["SHADOWCODE_LIVE_LLAMA"]!),
                                          actionToolbox: ActionToolbox(fetcher: web.fetcher(), wikipediaBase: { _ in base }))
        try await coordinator.bootstrap()
        let clock = ContinuousClock()
        try await coordinator.importModel(ModelCatalog.qwen3_4b, from: URL(fileURLWithPath: environment["SHADOWCODE_LIVE_MODEL"]!))
        let hermes = URL(fileURLWithPath: environment["SHADOWCODE_LIVE_HERMES"]!)
        let agentID = newID()
        let check = await coordinator.checkConnection(kind: .hermes, executable: hermes, modelID: ModelCatalog.qwen3_4b.id, agentID: agentID)
        try #require(check.outcome == .passed, "\(check.summary)")
        let agent = try await coordinator.connect(kind: .hermes, name: "Hermes", executable: hermes, modelID: ModelCatalog.qwen3_4b.id,
                                                  agentID: agentID, check: check)
        let workspace = try await coordinator.addWorkspace(name: "Demo", folder: project)
        let room = try await coordinator.createRoom(workspaceID: workspace.id, title: "Live tools", agentIDs: [agent.id])

        /// Sends `text`, approves the first card (which must be `kind`) and returns the reply.
        func run(_ text: String, expecting kind: ApprovalKind) async throws -> (reply: String, card: ApprovalRequest?) {
            let started = clock.now
            let task = try #require(try await coordinator.send(text, roomID: room.id).first)
            #expect(try await eventually(.seconds(600)) {
                let pending = try await coordinator.approvals(pendingOnly: true)
                let state = try await coordinator.tasks(roomID: room.id).first { $0.id == task.id }?.state
                return !pending.isEmpty || state?.isTerminal == true
            })
            let card = try await coordinator.approvals(pendingOnly: true).first
            if let card {
                print("LIVE card kind=\(card.kind) title=\(card.title) after=\(clock.now - started)")
                #expect(card.kind == kind)
                // Hermes gives up after 30 s; the card must run out first.
                #expect((card.expiresAt?.timeIntervalSince(card.createdAt) ?? .infinity) <= 27.5)
                try await coordinator.decide(approvalID: card.id, optionID: "allow_once")
            }
            #expect(try await eventually(.seconds(600)) {
                try await coordinator.tasks(roomID: room.id).first { $0.id == task.id }?.state.isTerminal == true
            })
            let reply = try await coordinator.messages(roomID: room.id).last { $0.sender == .agent(agent.id) }?.body ?? ""
            print("LIVE reply duration=\(clock.now - started) text=\(reply.prefix(300))")
            return (reply, card)
        }

        let document = try await run("Use the create_document tool to make a PDF titled \"Fruit list\" containing a heading "
                                     + "and a bullet list of three fruits.", expecting: .document)
        #expect(document.card != nil, "Hermes didn't call create_document")
        let folder = data.appendingPathComponent("Documents/\(room.id)")
        let made = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        print("LIVE documents=\(made)")
        let pdf = try #require(made.first { $0.hasSuffix(".pdf") }.map { folder.appendingPathComponent($0) })
        #expect(PDFDocument(url: pdf)?.pageCount ?? 0 >= 1)

        let page = base.appendingPathComponent("page").absoluteString
        let fetched = try await run("Use the web_fetch tool to read \(page) and tell me the page's title.", expecting: .fetch)
        #expect(fetched.card != nil, "Hermes didn't call web_fetch")
        #expect(fetched.reply.contains("Test"))
        print("LIVE gateway=\(await coordinator.gatewayStats())")
        await coordinator.shutdown()
    }
}
