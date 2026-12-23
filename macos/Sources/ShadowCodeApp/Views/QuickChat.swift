import AppKit
import ShadowCodeKit
import SwiftUI

/// A floating panel for a quick message to a room, from any app (global shortcut, the menu
/// bar companion or Window › Quick Chat). It doesn't bring ShadowCode's main window
/// forward; Escape or the shortcut again closes it.
@MainActor
public final class QuickChatController {
    public static let shared = QuickChatController()
    private var panel: QuickChatPanel?
    public var isVisible: Bool { panel?.isVisible ?? false }
    /// Raised each time the panel opens, so the message field takes focus.
    var focusToken = 0

    public func toggle(model: AppModel) {
        if let panel, panel.isVisible { close() } else { show(model: model) }
    }

    public func show(model: AppModel) {
        let panel = self.panel ?? makePanel(model: model)
        self.panel = panel
        focusToken += 1
        panel.contentView = NSHostingView(rootView: QuickChatView(focusToken: focusToken, close: { [weak self] in self?.close() })
            .environment(model))
        if !panel.isVisible { panel.center() }
        panel.makeKeyAndOrderFront(nil)
        Task {
            await model.loadQuickChat()
            // Typing goes straight to the message field (SwiftUI otherwise gives the first
            // key view, the room picker, the focus).
            if let field = Self.messageField(in: panel.contentView) { panel.makeFirstResponder(field) }
        }
    }

    static func messageField(in view: NSView?) -> NSTextView? {
        guard let view else { return nil }
        if let text = view as? NSTextView, text.isEditable { return text }
        for child in view.subviews { if let found = messageField(in: child) { return found } }
        return nil
    }

    public func close() {
        panel?.orderOut(nil)
    }

    private func makePanel(model: AppModel) -> QuickChatPanel {
        let panel = QuickChatPanel(contentRect: NSRect(x: 0, y: 0, width: 520, height: 380),
                                   styleMask: [.titled, .closable, .resizable, .fullSizeContentView, .nonactivatingPanel],
                                   backing: .buffered, defer: true)
        panel.title = "Quick Chat"
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        panel.minSize = NSSize(width: 420, height: 300)
        panel.setFrameAutosaveName("QuickChat")
        panel.onCancel = { [weak self] in self?.close() }
        return panel
    }
}

final class QuickChatPanel: NSPanel {
    var onCancel: (() -> Void)?
    override var canBecomeKey: Bool { true }
    override func cancelOperation(_ sender: Any?) { onCancel?() }
}

struct QuickChatView: View {
    @Environment(AppModel.self) private var model
    let focusToken: Int
    let close: () -> Void

    var rooms: [Room] { Room.sidebarOrder(model.rooms.filter { !$0.isArchived }) }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "bubble.left.and.text.bubble.right").foregroundStyle(.secondary).accessibilityHidden(true)
                Picker("Room", selection: Binding(get: { model.quickChatRoom?.id ?? "" }, set: { model.quickChatRoomID = $0 })) {
                    ForEach(rooms) { Text($0.title).tag($0.id) }
                }
                .labelsHidden()
                .fixedSize()
                Spacer()
                Button("Open in ShadowCode") {
                    if let room = model.quickChatRoom { model.open(.room(room.id)) } else { model.showMainWindow() }
                    close()
                }
                .controlSize(.small)
            }
            .padding(.horizontal, 14)
            .padding(.top, 30)
            .padding(.bottom, 8)
            Divider()
            if let room = model.quickChatRoom {
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 12) { // six messages: no lazy height estimates
                            if model.quickChatMessages.isEmpty {
                                Text("Nothing here yet. Your message goes to \(room.title).")
                                    .foregroundStyle(.hintInk)
                            }
                            ForEach(model.quickChatMessages) { message in
                                QuickChatMessage(message: message, streamed: model.streaming[message.id]).id(message.id)
                            }
                        }
                        .padding(14)
                    }
                    .defaultScrollAnchor(.bottom)
                    .onChange(of: model.quickChatMessages.last?.id) { _, id in if let id { proxy.scrollTo(id, anchor: .bottom) } }
                }
                ComposerView(room: room, quickChat: true, focusToken: focusToken).id(room.id)
            } else {
                ContentUnavailableView("No room yet", systemImage: "bubble.left.and.bubble.right",
                                       description: Text("Open ShadowCode to create a room, then come back here.").foregroundStyle(.hintInk))
            }
        }
        .frame(minWidth: 420, minHeight: 300)
        .onChange(of: model.quickChatRoom?.id) { Task { await model.loadQuickChat() } }
    }
}

private struct QuickChatMessage: View {
    @Environment(AppModel.self) private var model
    let message: Message
    let streamed: String?

    var name: String {
        switch message.sender {
        case .user: "You"
        case .agent(let id): model.agent(id)?.name ?? "Removed agent"
        case .system, .room: "ShadowCode"
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Group {
                if case .agent(let id) = message.sender, let agent = model.agent(id) {
                    AgentAvatar(agent, size: 20)
                } else {
                    Image(systemName: message.sender == .user ? "person.crop.circle.fill" : "info.circle")
                        .font(.title3).foregroundStyle(.secondary).frame(width: 20)
                }
            }
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(name).font(.caption.weight(.semibold))
                let body = streamed ?? message.body
                if body.isEmpty && !message.complete {
                    Text("Working…").foregroundStyle(.secondary)
                } else if message.contentType == .notice || message.contentType == .error {
                    Text(body).textSelection(.enabled)
                } else {
                    MarkdownView(text: body, growing: streamed != nil && !message.complete).textSelection(.enabled)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isStaticText) // in every style: see ToolCallRow
    }
}
