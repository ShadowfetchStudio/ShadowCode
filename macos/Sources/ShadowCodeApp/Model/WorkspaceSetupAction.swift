import ShadowCodeKit

/// A provider-backed agent can work without a model download. Offer only
/// the setup needed for a live connection, including a way back after Skip.
enum WorkspaceSetupAction: Equatable {
    case choose, add, download, reconnect, project, conversation

    static func next(agents: [AgentRecord], hasModel: Bool, hasProject: Bool,
                     needsModel: (AgentKind) -> Bool) -> Self {
        let active = agents.filter { !$0.isRemoved }
        guard !active.isEmpty else { return hasModel ? .add : .choose }
        let connected = active.filter { $0.state == .connected }
        if !hasModel && (connected.isEmpty ? active : connected).allSatisfy({ needsModel($0.kind) }) {
            return .download
        }
        guard !connected.isEmpty else { return .reconnect }
        return hasProject ? .conversation : .project
    }

    var guidance: String {
        switch self {
        case .choose: "Choose the agents you want to work with. Some use a local model. Others connect through your account."
        case .add: "Your local model is ready. Connect an agent to use it."
        case .download: "Choose a model for your local agents. The model runs on this Mac. Tools can still use the network."
        case .reconnect: "Check your agents and reconnect one to start a conversation."
        case .project: "Choose the folder where your agents will work."
        case .conversation: "Choose a room in the sidebar, or start a new conversation."
        }
    }
}

extension AppModel {
    var workspaceSetup: WorkspaceSetupAction {
        WorkspaceSetupAction.next(agents: agents, hasModel: !installedModels.isEmpty,
                                  hasProject: !workspaces.isEmpty) {
            coordinator.adapter($0).capabilities.contains(.localModel)
        }
    }
}
