import AppKit
import Foundation
import SwiftUI
import Testing
@testable import ShadowCodeApp
@testable import ShadowCodeKit

@MainActor @Suite(.serialized) struct GrokBotGuidanceTests {
    /// Accept a webhook locally and let each test decide when its result arrives.
    private actor Routine {
        private var bodies: [JSONValue] = []
        var count: Int { bodies.count }

        func receive(_ request: URLRequest) throws -> (Data, HTTPURLResponse) {
            bodies.append(try JSONValue.decode(request.httpBody ?? Data()))
            return (Data(), HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!)
        }

        func finish(_ index: Int, with reply: String) throws {
            let body = bodies[index]
            let folder = URL(fileURLWithPath: try #require(body["deliver_to"].string))
            let marker: JSONValue = ["task_id": body["task_id"], "nonce": body["nonce"]]
            try Data(reply.utf8).write(to: folder.appendingPathComponent("result.md"))
            try marker.encoded().write(to: folder.appendingPathComponent("result.json"), options: .atomic)
        }
    }

    private func fixture(_ routine: Routine) async throws -> (AppModel, URL) {
        let bot = GrokBotAdapter(limiter: GrokBotRateLimiter(), transport: { try await routine.receive($0) },
                                 app: OnboardingTests.fakeAgent)
        return try await OnboardingTests().makeModel([.grokBot: bot])
    }

    private func checking(_ body: @MainActor () async throws -> Void, cleanup: @MainActor () async -> Void) async throws {
        do { try await body() } catch {
            await cleanup()
            throw error
        }
        await cleanup()
    }

    private func close(_ hosted: HostedView?) async {
        guard let hosted else { return }
        if let sheet = hosted.window.attachedSheet {
            _ = await hosted.press("Cancel")
            if !(await eventually(.seconds(1)) { hosted.window.attachedSheet == nil }),
               hosted.window.attachedSheet === sheet {
                hosted.window.endSheet(sheet, returnCode: .cancel)
            }
            #expect(await eventually { hosted.window.attachedSheet == nil })
        }
        hosted.close()
    }

    /// Host the same command as both MessageRow menus without opening a system menu.
    private struct RegenerateControl: View {
        @Environment(AppModel.self) private var model
        let reply: Message
        @State private var pending: RepeatRequest?

        var body: some View {
            RepeatRequestButton(request: .regenerate(reply), pending: $pending)
                .confirmGrokBotRepeat($pending, model: model)
        }
    }

    @Test func returnAndTestAgainEachShowPlanUsageBeforeSending() async throws {
        let routine = Routine()
        let (app, _) = try await fixture(routine)
        let setup = GrokBotSetupModel(app: app)
        setup.webhook = "https://example.invalid/routine"
        setup.key = "fixture key"
        let view = HostedView(GrokBotSetupView(setup: setup), model: app)
        try await checking {
            await view.settle()
            let first = ScreenText.text(in: view)
            #expect(first.contains("Test Connection") && first.contains("remote request") && first.contains("count toward your plan"))
            #expect(await routine.count == 0)
            view.press(36, []) // Return
            try #require(await eventually { await routine.count == 1 })
            try #require(await view.press("Stop Waiting"))
            try #require(await eventually { if case .failed = setup.state { true } else { false } })
            await view.settle()
            let again = ScreenText.text(in: view)
            #expect(again.contains("Test Again") && again.contains("another remote request") && again.contains("count toward your plan"))
            #expect(await routine.count == 1)
            try #require(await view.press("Test Again"))
            try #require(await eventually { await routine.count == 2 })
            try await routine.finish(1, with: ConnectionCheck.phrase)
            try #require(await eventually { if case .connected = setup.state { true } else { false } })
            #expect(await routine.count == 2)
        } cleanup: {
            await close(view)
            await setup.discardIfUnconnected()
            await app.shutdown()
        }
    }

    @Test func onlyMatchingAttemptsSuppressRetry() async throws {
        let (app, _) = try await fixture(Routine())
        let original = TaskRecord(workspaceID: "w", roomID: "r", ownerAgentID: "a",
                                  correlationID: "c", objective: "First", state: .failed)
        let retry = TaskRecord(workspaceID: "w", roomID: "r", ownerAgentID: "a",
                               correlationID: "c", objective: "Again", dependencies: [original.id])
        let request = RepeatRequest.retry(original)
        for variant in 0..<7 {
            var other = retry
            switch variant {
            case 0: other.correlationID = "other"
            case 1: other.ownerAgentID = "other"
            case 2: other.roomID = "other"
            case 3: other.branchID = "other"
            case 4: other.state = .failed
            case 5: other.state = .cancelled
            default: other.dependencies = []
            }
            app.allTasks = [original, other]
            #expect(!request.alreadyRetried(in: app))
        }
        app.allTasks = [retry, original]
        #expect(request.alreadyRetried(in: app))
        app.allTasks = [original]
        #expect(!request.alreadyRetried(in: app))
        app.roomTasks = [retry, original]
        app.allTasks = []
        #expect(request.alreadyRetried(in: app))
        app.roomTasks = []
        #expect(!request.alreadyRetried(in: app))
        request.send(in: app, confirmedGrokBot: true)
        #expect(app.error?.message == "No new request was sent.")
        await app.shutdown()
    }

    @Test func decliningRetrySendsNothingEvenWhenTheStoppedRunFinishesLate() async throws {
        let routine = Routine()
        let (app, folder) = try await fixture(routine)
        var hosted: HostedView?
        try await checking {
            let c = app.coordinator, id = newID()
            try await c.saveGrokBotRoutine(agentID: id, webhook: "https://example.invalid/routine", key: "fixture key")
            let passed = HealthCheck(outcome: .passed, summary: "ok", steps: [], reply: "ok", duration: .zero)
            _ = try await c.connect(kind: .grokBot, name: "Researcher", executable: OnboardingTests.fakeAgent,
                                    modelID: nil, agentID: id, check: passed)
            let workspace = try await app.project(for: folder)
            let room = try await c.createRoom(workspaceID: workspace.id, title: "Research", agentIDs: [id])
            let sent = try #require(try await c.send("Summarize", roomID: room.id).first)
            try #require(await eventually { await routine.count == 1 })
            try await c.stop(taskID: sent.id)
            try #require(try await eventually { try await c.tasks(roomID: room.id).first?.state == .cancelled })
            app.selection = .room(room.id)
            await app.reloadAll()
            try #require(await eventually { app.roomTasks.contains { $0.id == sent.id && $0.state == .cancelled } })
            let stopped = try #require(app.roomTasks.first { $0.id == sent.id })
            let view = HostedView(VStack {
                ActivityTaskRow(task: stopped)
                TaskRetryButton(taskID: stopped.id)
            }, model: app)
            hosted = view
            for label in ["Retry interrupted task", "Retry"] {
                try #require(await view.press(label))
                let question = await view.elements().filter(\.sheet).map { $0.label + " " + $0.value }.joined(separator: " ")
                #expect(question.contains("previous run may still finish") && question.contains("count toward your plan"))
                try #require(await view.press("Cancel"))
                try #require(await eventually { view.window.attachedSheet == nil })
                #expect(await routine.count == 1)
                #expect(try await c.tasks(roomID: room.id).count == 1)
            }
            try await routine.finish(0, with: "Late original")
            try #require(await view.press("Retry"))
            try #require(await eventually { view.window.attachedSheet != nil })
            #expect(await routine.count == 1)
            try #require(await view.press("Send Again"))
            try #require(await eventually { await routine.count == 2 })
            try await routine.finish(1, with: "Second reply")
            try #require(try await eventually {
                try await c.tasks(roomID: room.id).contains { $0.dependencies == [sent.id] && $0.state == .succeeded }
            })
            let replies = try await c.messages(roomID: room.id)
            let reply = try #require(replies.first { $0.body == "Second reply" })
            #expect(!replies.contains { $0.body == "Late original" })
            #expect(await routine.count == 2)

            await app.reloadAll()
            let controls = await view.elements()
            for status in ["This interrupted task was already retried", "This task was already retried"] {
                let matches = controls.filter { $0.label == status || $0.value == status }
                #expect(matches.count == 1, "\(controls.map { [$0.role, $0.label, $0.value] })")
            }
            #expect(!controls.contains { $0.label == "Retry" || $0.label == "Retry interrupted task" })
            RepeatRequest.retry(stopped).send(in: app, confirmedGrokBot: true)
            #expect(app.error?.message == "This task was already retried.")
            app.error = nil
            #expect(await routine.count == 2)

            await close(view)
            hosted = nil
            await app.reloadAll()
            try #require(await eventually { !app.activeTaskInRoom })
            let regenerate = HostedView(RegenerateControl(reply: reply), model: app)
            hosted = regenerate
            try #require(await regenerate.press("Regenerate"))
            try #require(await eventually { regenerate.window.attachedSheet != nil })
            try #require(await regenerate.press("Cancel"))
            try #require(await eventually { regenerate.window.attachedSheet == nil })
            #expect(await routine.count == 2)
            try #require(await regenerate.press("Regenerate"))
            try #require(await eventually { regenerate.window.attachedSheet != nil })
            try #require(await regenerate.press("Send Again"))
            try #require(await eventually { await routine.count == 3 })
            try await routine.finish(2, with: "New version")
            try #require(try await eventually {
                try await c.tasks(roomID: room.id).contains {
                    $0.revisionOf == reply.revisionRoot && $0.dependencies.isEmpty && $0.state == .succeeded
                }
            })
            #expect(await routine.count == 3)
        } cleanup: {
            await close(hosted)
            await app.shutdown()
        }
    }

    @Test func localRetryStillTakesOnePress() async throws {
        let fixture = try await InterfaceFixture(agents: ["Local"])
        var hosted: HostedView?
        try await checking {
            let room = try await fixture.room("Local work")
            let failed = TaskRecord(workspaceID: room.workspaceID, roomID: room.id, ownerAgentID: fixture.agents[0].id,
                                    correlationID: newID(), objective: "Try again", state: .failed)
            try await fixture.coordinator.store.createTask(failed, message: nil)
            let view = HostedView(ActivityTaskRow(task: failed), model: fixture.model)
            hosted = view
            try #require(await view.press("Retry"))
            #expect(try await eventually {
                try await fixture.coordinator.tasks(roomID: room.id).contains { $0.dependencies == [failed.id] }
            })
            #expect(view.window.attachedSheet == nil)
        } cleanup: {
            await close(hosted)
            await fixture.close()
        }
    }

    @Test func historicalOwnersCannotReceiveRepeatsEvenWithAnOpenConfirmation() async throws {
        let fixture = try await InterfaceFixture(agents: ["Former"])
        let app = fixture.model
        var hosted: HostedView?
        try await checking {
            let room = try await fixture.room("History")
            let owner = fixture.agents[0].id
            let task = TaskRecord(workspaceID: room.workspaceID, roomID: room.id, ownerAgentID: owner,
                                  correlationID: newID(), objective: "Past work", state: .failed)
            let reply = Message(workspaceID: room.workspaceID, roomID: room.id, sender: .agent(owner),
                                recipient: .user, correlationID: task.correlationID, body: "Partial", taskID: task.id)
            try await fixture.coordinator.store.createTask(task, message: reply)
            // Simulate a directory refresh independently of the persisted participant.
            // The unchanged store would still accept the task if a stale button fired.
            app.agentDirectory[owner]?.kind = .grokBot
            let view = HostedView(VStack {
                ActivityTaskRow(task: task)
                RegenerateControl(reply: reply)
            }, model: app)
            hosted = view
            try #require(await view.press("Retry"))
            try #require(await eventually { view.window.attachedSheet != nil })
            var withoutOwner = room
            withoutOwner.agentIDs = []
            app.rooms = [withoutOwner]
            try #require(await view.press("Send Again"))
            try #require(await eventually { view.window.attachedSheet == nil })
            let missing = await view.elements()
            #expect(!missing.contains { ["Retry", "Regenerate"].contains($0.label) })
            app.rooms = [room]
            app.agentDirectory[owner]?.removedAt = .now
            let removed = await view.elements()
            #expect(!removed.contains { ["Retry", "Regenerate"].contains($0.label) })
            #expect(try await fixture.coordinator.tasks(roomID: room.id).map(\.id) == [task.id])
        } cleanup: {
            await close(hosted)
            await fixture.close()
        }
    }
}
