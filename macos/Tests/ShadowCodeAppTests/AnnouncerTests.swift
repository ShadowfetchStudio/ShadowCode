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
}
