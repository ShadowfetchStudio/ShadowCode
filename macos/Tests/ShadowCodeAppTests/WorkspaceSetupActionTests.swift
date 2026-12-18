import Foundation
import Testing
import ShadowCodeKit
@testable import ShadowCodeApp

struct WorkspaceSetupActionTests {
    func agent(_ kind: AgentKind, state: AgentConnectionState = .connected) -> AgentRecord {
        AgentRecord(kind: kind, name: kind.displayName, executablePath: "/fixture", modelID: nil,
                    state: state, lastCheckAt: nil, lastCheckSummary: "")
    }

    func next(_ agents: [AgentRecord], local: Bool = false, project: Bool = false) -> WorkspaceSetupAction {
        WorkspaceSetupAction.next(agents: agents, hasModel: local, hasProject: project) { $0 == .hermes }
    }

    @Test func freshInstallOffersSetupWithoutForcingADownload() {
        #expect(next([]) == .choose)
        #expect(next([], local: true) == .add)
        var removed = agent(.hermes)
        removed.removedAt = .now
        #expect(next([removed]) == .choose)
    }

    @Test func connectedRemoteAgentNeedsOnlyAProject() {
        #expect(next([agent(.grok)]) == .project)
        #expect(next([agent(.hermes), agent(.grok)], project: true) == .conversation)
        #expect(next([agent(.hermes, state: .disconnected), agent(.grok)]) == .project)
    }

    @Test func unavailableAgentsShowTheActionThatCanUnblockThem() {
        #expect(next([agent(.hermes)]) == .download)
        #expect(next([agent(.hermes)], local: true) == .project)
        #expect(next([agent(.hermes, state: .needsAttention)], local: true) == .reconnect)
        #expect(next([agent(.grok, state: .disconnected)], project: true) == .reconnect)
        #expect(next([agent(.hermes), agent(.grok, state: .disconnected)]) == .download)
    }
}
