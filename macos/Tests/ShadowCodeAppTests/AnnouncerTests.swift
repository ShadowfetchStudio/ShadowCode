import AppKit
import Foundation
import Testing
@testable import ShadowCodeApp
@testable import ShadowCodeKit

/// SC-010: what VoiceOver is told while ShadowCode is in front.
@MainActor @Suite(.serialized) struct AnnouncerTests {
    @Test func requestsRepliesFailuresAndExpiryAreEachSpokenOnce() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let room = try await app.room("Review")
        app.model.selection = .room(room.id)
        func count(_ text: String) -> Int { app.spoken.filter { $0.text.contains(text) }.count }

        _ = try await app.coordinator.send("EDIT one.txt", roomID: room.id)
        #expect(await eventually { count("Ada is waiting for you") == 1 })
        #expect(app.spoken.first { $0.text.contains("waiting") }?.urgent == true)
        // Reading the same request again is not news.
        await app.model.reloadAll()
        try await Task.sleep(for: .milliseconds(500))
        #expect(count("Ada is waiting for you") == 1)
        let request = try #require(app.model.pendingApprovals.first)
        app.model.decide(request, allow: true)
        #expect(await eventually { count("Ada finished in Review") == 1 })

        _ = try await app.coordinator.send("DIE", roomID: room.id)
        #expect(await eventually { count("Ada couldn't finish in Review") == 1 })

        await app.coordinator.setApprovalExpiryOverride(.seconds(1))
        _ = try await app.coordinator.send("EDIT two.txt", roomID: room.id)
        #expect(await eventually { count("Ada’s request ran out of time and was denied") == 1 })
        #expect(await eventually { count("Ada finished in Review") == 2 })
        #expect(app.spoken.count <= 6 && count("Ada is waiting for you") == 2)
        await app.close()
    }

    @Test func streamingTextIsNeverSpoken() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let room = try await app.room("Review")
        app.model.selection = .room(room.id)
        let task = try #require(try await app.coordinator.send("HANG", roomID: room.id).first)
        #expect(await eventually { !app.model.streaming.isEmpty })
        try await Task.sleep(for: .seconds(1))
        #expect(app.spoken.isEmpty)
        // Stopping your own task is not news either.
        try await app.coordinator.stop(taskID: task.id)
        #expect(await eventually { app.model.roomTasks.first { $0.id == task.id }?.state == .cancelled })
        try await Task.sleep(for: .milliseconds(500))
        #expect(app.spoken.isEmpty)
        await app.close()
    }

    @Test func anExplicitResultIsHeardAfterThreeUrgentRequests() async throws {
        let announcer = Announcer()
        var spoken: [Announcer.Spoken] = []
        announcer.gathering = .milliseconds(20)
        announcer.isFront = { true }
        announcer.speak = { spoken.append($0) }
        announcer.announce("A finished.")
        announcer.announceResult("Kept Bo’s edit in notes.md.")
        for agent in ["B", "C", "D"] { announcer.announce("\(agent) is waiting.", urgent: true) }
        try #require(await eventually { spoken.count == 1 })
        #expect(spoken == [.init(text: "B is waiting. C is waiting. D is waiting. Kept Bo’s edit in notes.md. And 1 more.",
                                 urgent: true)])
    }

    @Test func eventsCloseTogetherBecomeOneMessageWithRequestsFirst() async throws {
        let announcer = Announcer()
        var spoken: [Announcer.Spoken] = []
        announcer.speak = { spoken.append($0) }
        announcer.isFront = { true }
        announcer.announce("Bo finished.")
        announcer.announce("Ada is waiting.", urgent: true)
        announcer.announce("Cy finished.")
        announcer.announce("Di finished.")
        #expect(await eventually { !spoken.isEmpty })
        #expect(spoken == [.init(text: "Ada is waiting. Bo finished. Cy finished. And 1 more.", urgent: true)])
        // Moving through a list speaks where it stops.
        for name in ["Ada", "Bo", "Cy"] { announcer.announceLatest(name, key: "mentions") }
        #expect(await eventually { spoken.count == 2 })
        #expect(spoken.last?.text == "Cy")
        // Nothing is spoken for an app in the background.
        announcer.isFront = { false }
        announcer.announce("Ada is waiting.", urgent: true)
        try await Task.sleep(for: .milliseconds(400))
        #expect(spoken.count == 2)
    }

    // MARK: SC-109

    /// Every message, one for each result, for a model whose app is in front.
    private final class Heard { var all: [String] = [] }
    private func listen(_ model: AppModel) -> Heard {
        let heard = Heard()
        model.announcer.isFront = { true }
        model.announcer.speak = { heard.all.append($0.text) }
        return heard
    }

    @Test func firstSetupSpeaksHowEachAgentsConnectionEnded() async throws {
        typealias Scripted = OnboardingTests.ScriptedAdapter
        let (model, _) = try await OnboardingTests().makeModel([.hermes: Scripted(kind: .hermes, localModel: true), .pi: Scripted(kind: .pi),
                                                                .goose: Scripted(kind: .goose, authRequired: true),
                                                                .opencode: Scripted(kind: .opencode, ready: false)])
        model.modelLimits = ModelLimits(physicalBytes: 24 << 30)
        let heard = listen(model)
        let setup = try #require(model.onboarding)
        for (id, words) in [("pi", "Pi: Connected."), ("hermes", "Hermes Agent: Needs a local model."), ("goose", "goose: "),
                            ("opencode", "OpenCode: Not installed on this Mac.")] {
            heard.all = []
            await setup.connect(try #require(AgentDirectory.entry(id)))
            #expect(await eventually(.seconds(3)) { !heard.all.isEmpty }, "nothing was said about \(id)")
            try await Task.sleep(for: .milliseconds(500))
            #expect(heard.all.count == 1 && heard.all.first?.hasPrefix(words) == true, "\(heard.all)")
            #expect(heard.all.first?.contains("Asking") == false, "only the end is spoken")
        }
        await model.shutdown()
    }

    @Test func grokBotSetupSpeaksHowItsTestEnded() async throws {
        let app = try appTestScratch.get().appendingPathComponent("gb-\(UUID().uuidString.prefix(8))/Grok Bot.app")
        try FileManager.default.createDirectory(at: app, withIntermediateDirectories: true)
        let adapter = GrokBotAdapter(checkTimeout: .seconds(10), limiter: GrokBotRateLimiter(),
                                     transport: OnboardingTests.simulatedGrokBot(key: "fake-routine-key"), app: app)
        let (model, _) = try await OnboardingTests().makeModel([.grokBot: adapter])
        let heard = listen(model)
        let onboarding = try #require(model.onboarding)
        onboarding.setUpGrokBot(try #require(AgentDirectory.entry("grokbot")))
        let setup = try #require(onboarding.grokBotSetup)
        setup.webhook = "https://example.invalid/routines/trigger"
        for (key, words) in [("wrong-routine-key", "refused the webhook key"), ("fake-routine-key", "Connected.")] {
            heard.all = []
            setup.key = key
            setup.startTest()
            #expect(await eventually(.seconds(12)) { !heard.all.isEmpty }, "nothing was said")
            try await Task.sleep(for: .milliseconds(500))
            #expect(heard.all.count == 1 && heard.all.first?.contains(words) == true, "\(heard.all)")
        }
        #expect(onboarding.states["grokbot"]?.isConnected == true)
        await model.shutdown()
    }

    @Test func aFailedAgentDownloadIsSpoken() async throws {
        let (model, project) = try await AppModelTests().makeModel()
        let heard = listen(model)
        var release = try #require(RuntimeInstall.release(for: .opencode))
        // Refused before anything is fetched.
        release.url = project.appending(path: "fixture")
        model.installRuntime(release) { _ in Issue.record("Fixture was installed") }
        #expect(await eventually(.seconds(3)) { !heard.all.isEmpty }, "nothing was said")
        let failure = try #require(model.runtimeInstalls[release.kind]?.failure)
        try await Task.sleep(for: .milliseconds(500))
        #expect(heard.all.count == 1 && heard.all.first?.contains(failure.message) == true, "\(heard.all)")
        await model.shutdown()
    }

    // MARK: A11Y-R3-1

    /// A sign-in ends while the browser is in front. Its result is spoken once, when ShadowCode is in
    /// front again. News about the work itself is on the screen by then and is not repeated.
    @Test func aResultThatCameInTheBackgroundIsSpokenWhenTheAppIsInFrontAgain() async throws {
        let (model, _) = try await OnboardingTests().makeModel([.pi: OnboardingTests.ScriptedAdapter(kind: .pi)])
        let heard = listen(model)
        var front = false
        model.announcer.isFront = { front }
        let delegate = AppDelegate()
        delegate.model = model
        func comeForward() {
            front = true
            (delegate as NSApplicationDelegate).applicationDidBecomeActive?(Notification(name: NSApplication.didBecomeActiveNotification))
        }
        model.bridge.announce("Connected to T3 Code.")
        await (try #require(model.onboarding)).connect(try #require(AgentDirectory.entry("pi")))
        model.announcer.announce("Ada finished in Review.")
        try await Task.sleep(for: .milliseconds(500))
        #expect(heard.all.isEmpty, "nothing is spoken over another app")
        comeForward()
        #expect(await eventually(.seconds(3)) { !heard.all.isEmpty }, "the results were lost")
        #expect(heard.all.count == 1 && heard.all.first?.hasPrefix("Connected to T3 Code. Pi: Connected.") == true, "\(heard.all)")
        #expect(heard.all.first?.contains("Ada") == false)

        // The app leaves the front in the moment before a result is spoken.
        model.bridge.announce("The connection test failed.")
        front = false
        try await Task.sleep(for: .milliseconds(500))
        #expect(heard.all.count == 1)
        comeForward()
        #expect(await eventually(.seconds(3)) { heard.all.last == "The connection test failed." }, "\(heard.all)")
        comeForward()
        try await Task.sleep(for: .milliseconds(500))
        #expect(heard.all.count == 2, "each result is spoken once")
        await model.shutdown()
    }
}
