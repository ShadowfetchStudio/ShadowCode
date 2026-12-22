import AppKit
import Foundation
import ShadowCodeKit
@preconcurrency import UserNotifications

/// Where a notification takes the user when clicked.
public enum NotificationTarget: Equatable, Sendable {
    case room(String)
    case inbox

    var encoded: String {
        switch self {
        case .room(let id): "room:\(id)"
        case .inbox: "inbox"
        }
    }

    init?(encoded: String) {
        if encoded == "inbox" { self = .inbox }
        else if encoded.hasPrefix("room:") { self = .room(String(encoded.dropFirst(5))) }
        else { return nil }
    }
}

public struct PlannedNotification: Equatable, Sendable {
    public var id: String
    public var title: String
    public var body: String
    public var target: NotificationTarget
    /// An agent is waiting for an answer, and the request runs out.
    public var urgent = false

    /// The same event as VoiceOver says it while ShadowCode is in front.
    var announcement: String {
        target == .inbox ? "\(title). \(body)" : "\(title)."
    }
}

/// Decides which changes deserve a notification: a task the user sent finished or failed,
/// or an agent started waiting for approval. Stopping a task yourself, tasks that were
/// already finished when ShadowCode started, and anything seen before are never announced.
public enum NotificationPlanner {
    public static func plan(previousStates: [String: TaskState], tasks: [TaskRecord], previousApprovalIDs: Set<String>,
                            approvals: [ApprovalRequest], agents: [String: AgentRecord], rooms: [String: Room]) -> [PlannedNotification] {
        var result: [PlannedNotification] = []
        for task in tasks {
            guard let before = previousStates[task.id], before != task.state, !before.isTerminal else { continue }
            let agent = agents[task.ownerAgentID]?.name ?? "An agent"
            let room = rooms[task.roomID]?.title ?? "a room"
            switch task.state {
            case .succeeded:
                result.append(PlannedNotification(id: "task-\(task.id)", title: "\(agent) finished in \(room)",
                                                  body: summary(task.resultSummary ?? task.objective), target: .room(task.roomID)))
            case .failed:
                result.append(PlannedNotification(id: "task-\(task.id)", title: "\(agent) couldn't finish in \(room)",
                                                  body: summary(task.failureReason ?? task.objective), target: .inbox))
            default:
                break
            }
        }
        for approval in approvals where approval.state == .pending && !previousApprovalIDs.contains(approval.id) {
            let agent = agents[approval.agentID]?.name ?? "An agent"
            result.append(PlannedNotification(id: "approval-\(approval.id)", title: "\(agent) is waiting for you",
                                              body: "Asks to: \(summary(approval.title)). Review it in ShadowCode.", target: .inbox, urgent: true))
        }
        return result
    }

    /// Requests that ran out of time since the last look (not ones a stop or the agent closed).
    static func expired(previousApprovalIDs: Set<String>, approvals: [ApprovalRequest], agents: [String: AgentRecord],
                        now: Date = .now) -> [String] {
        approvals.filter { approval in
            approval.state == .expired && previousApprovalIDs.contains(approval.id)
                && approval.expiresAt.map { $0 <= now.addingTimeInterval(1) } == true
        }.map { "\(agents[$0.agentID]?.name ?? "An agent")’s request ran out of time and was denied." }
    }

    static func summary(_ text: String) -> String {
        let line = text.split(whereSeparator: \.isNewline).first.map(String.init) ?? text
        return line.count > 140 ? String(line.prefix(139)) + "…" : line
    }
}

/// Posts ShadowCode's notifications through Notification Center. Off until the user turns
/// it on in Settings › General, which is also when macOS asks for permission; ShadowCode
/// never prompts on its own. Notifications are posted only while ShadowCode isn't the
/// active app (when it is, the Inbox badge and the room already show the change).
@MainActor @Observable
public final class TaskNotifier: NSObject {
    public private(set) var authorization: UNAuthorizationStatus = .notDetermined
    public var enabled: Bool = UserDefaults.standard.bool(forKey: "notifications.enabled") {
        didSet { UserDefaults.standard.set(enabled, forKey: "notifications.enabled") }
    }
    /// Called when the user clicks a notification.
    public var onOpen: ((NotificationTarget) -> Void)?
    public private(set) var posted = 0

    /// Notification Center needs an app bundle; tests and `swift run` have none.
    private var center: UNUserNotificationCenter? {
        Bundle.main.bundleIdentifier == nil || Bundle.main.bundleURL.pathExtension != "app" ? nil : .current()
    }

    public func refresh() async {
        guard let center else { return }
        center.delegate = self
        authorization = await center.notificationSettings().authorizationStatus
    }

    /// Turns notifications on or off; turning them on asks macOS for permission if needed.
    public func setEnabled(_ on: Bool) async {
        enabled = on
        guard on, let center else { return }
        center.delegate = self
        if authorization == .notDetermined {
            _ = try? await center.requestAuthorization(options: [.alert, .sound])
        }
        await refresh()
    }

    func post(_ notifications: [PlannedNotification], appIsActive: Bool) {
        guard enabled, !appIsActive, let center, authorization == .authorized || authorization == .provisional else { return }
        for item in notifications.prefix(5) {
            let content = UNMutableNotificationContent()
            content.title = item.title
            content.body = item.body
            content.userInfo = ["target": item.target.encoded]
            content.threadIdentifier = item.target.encoded
            center.add(UNNotificationRequest(identifier: item.id, content: content, trigger: nil))
            posted += 1
        }
    }
}

extension TaskNotifier: UNUserNotificationCenterDelegate {
    nonisolated public func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        let encoded = response.notification.request.content.userInfo["target"] as? String
        await MainActor.run {
            if let encoded, let target = NotificationTarget(encoded: encoded) { onOpen?(target) }
        }
    }
}
