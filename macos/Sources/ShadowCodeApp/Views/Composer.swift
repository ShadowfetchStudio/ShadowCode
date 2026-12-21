import AppKit
import ShadowCodeKit
import SwiftUI

/// Keys the composer hands to SwiftUI instead of the text.
enum ComposerKey { case submit, up, down, escape, tab }

/// The message field: an NSTextView, so input methods (marked text), dictation, spelling,
/// undo and services behave as in any Mac text field. Return sends; Shift-Return (and
/// Option-Return) inserts a line break; while an input method is composing, Return goes to
/// the input method.
struct ComposerTextView: NSViewRepresentable {
    @Binding var text: String
    @Binding var caret: Int
    @Binding var height: CGFloat
    /// When set, the caret moves here after the text is replaced (then it's cleared).
    @Binding var requestedCaret: Int?
    var placeholder: String
    var focusToken: Int
    var onKey: (ComposerKey) -> Bool

    static let minTextHeight: CGFloat = 22
    static let maxTextHeight: CGFloat = 130

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSTextView.scrollableTextView()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.scrollerStyle = .overlay
        scroll.borderType = .noBorder
        guard let textView = scroll.documentView as? NSTextView else { return scroll }
        textView.delegate = context.coordinator
        textView.font = .preferredFont(forTextStyle: .body)
        textView.textColor = .labelColor
        textView.drawsBackground = false
        textView.isRichText = false
        textView.importsGraphics = false
        textView.allowsUndo = true
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        // Underline misspellings, but never change what was typed: file names, code and
        // agent names must arrive exactly ("calc.py" was being corrected to "calculate.py").
        textView.isContinuousSpellCheckingEnabled = true
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.isAutomaticTextCompletionEnabled = false
        textView.isAutomaticLinkDetectionEnabled = false
        textView.isAutomaticDataDetectionEnabled = false
        textView.enabledTextCheckingTypes = NSTextCheckingResult.CheckingType.spelling.rawValue
        textView.textContainerInset = NSSize(width: 0, height: 3)
        textView.textContainer?.lineFragmentPadding = 2
        textView.setAccessibilityLabel("Message")
        textView.setAccessibilityPlaceholderValue(placeholder)
        textView.string = text
        context.coordinator.textView = textView
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        context.coordinator.parent = self
        guard let textView = scroll.documentView as? NSTextView else { return }
        textView.setAccessibilityPlaceholderValue(placeholder)
        // Never replace the text while an input method is composing.
        if textView.string != text && !textView.hasMarkedText() {
            textView.string = text
            context.coordinator.measure()
        }
        if let requestedCaret {
            let location = min(requestedCaret, (textView.string as NSString).length)
            textView.setSelectedRange(NSRange(location: location, length: 0))
            DispatchQueue.main.async { self.requestedCaret = nil }
        }
        if context.coordinator.focusToken != focusToken {
            context.coordinator.focusToken = focusToken
            DispatchQueue.main.async { textView.window?.makeFirstResponder(textView) }
        }
    }

    @MainActor final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: ComposerTextView
        weak var textView: NSTextView?
        var focusToken: Int

        init(_ parent: ComposerTextView) {
            self.parent = parent
            focusToken = parent.focusToken - 1 // focus on first appearance
        }

        func textDidChange(_ notification: Notification) {
            guard let textView else { return }
            parent.text = textView.string
            parent.caret = textView.selectedRange().location
            measure()
        }

        func textViewDidChangeSelection(_ notification: Notification) {
            guard let textView else { return }
            let location = textView.selectedRange().location
            if parent.caret != location { parent.caret = location }
        }

        func measure() {
            guard let textView, let container = textView.textContainer, let layout = textView.layoutManager else { return }
            layout.ensureLayout(for: container)
            let used = layout.usedRect(for: container).height + textView.textContainerInset.height * 2
            let height = min(max(used, ComposerTextView.minTextHeight), ComposerTextView.maxTextHeight)
            if abs(height - parent.height) > 0.5 {
                let binding = parent.$height
                DispatchQueue.main.async { binding.wrappedValue = height }
            }
        }

        func textView(_ textView: NSTextView, doCommandBy selector: Selector) -> Bool {
            if textView.hasMarkedText() { return false }
            switch selector {
            case #selector(NSResponder.insertNewline(_:)):
                if NSApp.currentEvent?.modifierFlags.contains(.shift) == true {
                    textView.insertNewlineIgnoringFieldEditor(nil)
                    return true
                }
                return parent.onKey(.submit)
            case #selector(NSResponder.moveUp(_:)): return parent.onKey(.up)
            case #selector(NSResponder.moveDown(_:)): return parent.onKey(.down)
            case #selector(NSResponder.cancelOperation(_:)): return parent.onKey(.escape)
            case #selector(NSResponder.insertTab(_:)): return parent.onKey(.tab)
            default: return false
            }
        }
    }
}

/// Mention detection for the composer: the "@query" that ends at the caret, if any.
public enum MentionQuery {
    public static func find(in text: String, caret: Int) -> (query: String, range: NSRange)? {
        let ns = text as NSString
        let end = min(max(caret, 0), ns.length)
        let at = ns.range(of: "@", options: .backwards, range: NSRange(location: 0, length: end))
        guard at.location != NSNotFound else { return nil }
        let query = ns.substring(with: NSRange(location: at.location + 1, length: end - at.location - 1))
        guard query.rangeOfCharacter(from: .whitespacesAndNewlines) == nil, query.count <= 40 else { return nil }
        if at.location > 0, let previous = UnicodeScalar(ns.character(at: at.location - 1)),
           !CharacterSet.whitespacesAndNewlines.contains(previous) { return nil }
        return (query, NSRange(location: at.location, length: end - at.location))
    }

    /// Agents whose "@Name" is still in the text (picked mentions the user deleted drop out).
    public static func stillMentioned(_ ids: [String], in text: String, agents: [AgentRecord]) -> [String] {
        guard !ids.isEmpty, text.contains("@") else { return [] }
        let named = Set(Coordinator.addressed(text, mentions: [], agents: agents).map(\.id))
        // Retain unresolved IDs for validation instead of silently broadcasting the draft.
        let known = Set(agents.map(\.id))
        return ids.filter { named.contains($0) || !known.contains($0) }
    }
}

struct ComposerView: View {
    @Environment(AppModel.self) private var model
    let room: Room
    /// The quick chat panel sends through its own path and keeps no draft (the main
    /// window's composer owns the room's draft).
    var quickChat = false
    var focusToken: Int?
    @State private var text = ""
    @State private var caret = 0
    @State private var requestedCaret: Int?
    @State private var textHeight = ComposerTextView.minTextHeight
    @State private var mentions: [String] = []
    @State private var attachments: [URL] = []
    @State private var highlighted = 0
    @State private var dismissedQuery: String?
    @State private var editedAt: Date?
    private var submission: AppModel.Submission? { model.submission(in: room.id, quickChat: quickChat) }
    private var delayed: Bool { submission?.delayed == true }
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var mention: (query: String, range: NSRange)? {
        guard let found = MentionQuery.find(in: text, caret: caret), found.query != dismissedQuery else { return nil }
        return found
    }

    var suggestions: [AgentRecord] {
        guard let query = mention?.query else { return [] }
        return model.roomAgents(room).filter { query.isEmpty || $0.name.localizedCaseInsensitiveContains(query) }
    }

    var placeholder: String {
        if room.isArchived { return "This room is archived. Restore it to continue." }
        if room.agentIDs.isEmpty { return "Add an agent to this room to send messages." }
        if room.paused { return "This room is paused. Messages wait until you resume." }
        return "Message the room, or @mention an agent"
    }

    var canSend: Bool {
        submission == nil && !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !room.agentIDs.isEmpty && !room.isArchived
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if !suggestions.isEmpty { suggestionList }
            if !attachments.isEmpty { attachmentChips }
            HStack(alignment: .bottom, spacing: 8) {
                if !quickChat {
                    Button { attach() } label: { Image(systemName: "paperclip") }
                        .buttonStyle(.borderless)
                        .help("Attach files from the project folder")
                        .accessibilityLabel("Attach files")
                }
                ZStack(alignment: .topLeading) {
                    if text.isEmpty {
                        Text(placeholder)
                            .foregroundStyle(.tertiary)
                            .padding(.leading, 2).padding(.top, 3)
                            .accessibilityHidden(true)
                            .allowsHitTesting(false)
                    }
                    // Passing the actor-isolated method directly crashes Swift 6.1.2 during IR generation.
                    ComposerTextView(text: Binding(get: { text }, set: { updateText($0) }), caret: $caret,
                                     height: $textHeight, requestedCaret: $requestedCaret,
                                     placeholder: placeholder, focusToken: focusToken ?? model.composerFocusToken, onKey: handle)
                        .frame(height: textHeight)
                }
                Button { dictate() } label: { Image(systemName: "mic") }
                    .buttonStyle(.borderless)
                    .help("Dictate (uses macOS Dictation)")
                    .accessibilityLabel("Dictate")
                Button { send() } label: {
                    Image(systemName: delayed ? "arrow.triangle.2.circlepath.circle.fill" : "arrow.up.circle.fill")
                        .font(.title2)
                        .symbolEffect(.rotate, options: .repeating, isActive: delayed && !reduceMotion)
                }
                .buttonStyle(.borderless)
                .disabled(!canSend)
                .help(delayed ? "Saving this message. You can keep editing." :
                      room.agentIDs.isEmpty ? "Add an agent to this room before sending." :
                      "Send (Return). Shift-Return for a new line.")
                .accessibilityLabel(delayed ? "Saving message" : "Send")
                .accessibilityHint(room.agentIDs.isEmpty ? "Disabled because no agent is in this room." : "")
            }
            .padding(10)
            .background(.background, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(.separator))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(minHeight: Layout.composerHeight.min)
        .frame(maxHeight: Layout.composerHeight.max + (suggestions.isEmpty ? 0 : 120))
        .task(id: submission != nil) {
            // SwiftUI may start an outgoing editor's task after selection moved.
            // Skip that read and still recheck cancellation when the result arrives.
            guard !quickChat, editedAt == nil, !Task.isCancelled, room.id == model.currentRoom?.id else { return }
            await loadDraft()
        }
        // Saved a moment after typing stops, per room.
        .task(id: editedAt) {
            guard editedAt != nil, !quickChat else { return }
            do {
                try await Task.sleep(for: .milliseconds(600))
                try await model.flushDraft(room.id)
            } catch {
                if !Task.isCancelled { model.error = UserFacingError(error) }
            }
        }
        .onChange(of: mention?.query) { highlighted = 0 }
        .onDisappear {
            guard !quickChat, editedAt != nil else { return }
            let id = room.id
            model.perform { try await model.flushDraft(id) }
        }
    }

    var suggestionList: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(suggestions.enumerated()), id: \.element.id) { index, agent in
                Button { insert(agent) } label: {
                    HStack(spacing: 8) {
                        AgentAvatar(agent, size: 18)
                        Text(agent.name)
                        if !agent.role.isEmpty { Text(agent.role).foregroundStyle(.secondary).lineLimit(1) }
                        Spacer()
                    }
                    .padding(.horizontal, 8).padding(.vertical, 4)
                    .background(index == highlighted ? Color.accentColor.opacity(0.18) : .clear, in: RoundedRectangle(cornerRadius: 5))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(index == highlighted ? .isSelected : [])
            }
            Text("↑↓ to choose, Return to insert, Escape to close").font(.caption2).foregroundStyle(.tertiary).padding(.horizontal, 8)
        }
        .padding(6)
        .frame(maxWidth: 320, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.separator))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Mention suggestions")
    }

    var attachmentChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack {
                ForEach(attachments, id: \.self) { url in
                    Button { attachments.removeAll { $0 == url } } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "doc")
                            Text(url.lastPathComponent).lineLimit(1)
                            Image(systemName: "xmark.circle.fill")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(.quaternary, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .help("Remove \(url.lastPathComponent)")
                    .accessibilityLabel("Remove attachment \(url.lastPathComponent)")
                }
            }
        }
    }

    func handle(_ key: ComposerKey) -> Bool {
        let open = !suggestions.isEmpty
        switch key {
        case .submit, .tab:
            if open { insert(suggestions[min(highlighted, suggestions.count - 1)]); return true }
            if key == .submit { send(); return true }
            return false
        case .up:
            guard open else { return false }
            highlighted = (highlighted - 1 + suggestions.count) % suggestions.count
            return true
        case .down:
            guard open else { return false }
            highlighted = (highlighted + 1) % suggestions.count
            return true
        case .escape:
            guard open else { return false }
            dismissedQuery = mention?.query
            return true
        }
    }

    func insert(_ agent: AgentRecord) {
        guard let mention else { return }
        let replacement = "@\(agent.name) "
        if !mentions.contains(agent.id) { mentions.append(agent.id) }
        updateText((text as NSString).replacingCharacters(in: mention.range, with: replacement))
        requestedCaret = mention.range.location + (replacement as NSString).length
        dismissedQuery = nil
    }

    func dictate() {
        model.composerFocusToken += 1
        DispatchQueue.main.async { NSApp.sendAction(Selector(("startDictation:")), to: nil, from: nil) }
    }

    func attach() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        if let root = model.currentWorkspace?.rootPath { panel.directoryURL = URL(fileURLWithPath: root) }
        panel.message = "Agents can read files in the project folder. Files elsewhere are mentioned by path only."
        guard panel.runModal() == .OK else { return }
        attachments += panel.urls.filter { !attachments.contains($0) }
    }

    func draft(at date: Date) -> Draft {
        let ids = mentions.isEmpty ? [] : MentionQuery.stillMentioned(mentions, in: text, agents: Array(model.agentDirectory.values))
        return Draft(roomID: room.id, body: text, mentions: ids, updatedAt: date)
    }

    func updateText(_ value: String) {
        text = value
        editedAt = quickChat ? .now : model.stageDraft(draft(at: .now))
    }

    func loadDraft() async {
        do {
            guard let draft = try await model.roomDraft(room.id), !Task.isCancelled,
                  editedAt == nil else { return }
            text = draft.body
            mentions = draft.mentions
            editedAt = draft.updatedAt
            requestedCaret = (draft.body as NSString).length
        } catch {
            if !Task.isCancelled { model.error = UserFacingError(error) }
        }
    }

    func send() {
        guard canSend else { return }
        let draft = draft(at: editedAt ?? .now)
        let revision = editedAt
        let files = attachments
        let root = model.workspaces.first { $0.id == room.workspaceID }.map { PathGuard(root: URL(fileURLWithPath: $0.rootPath)) }
        let list = files.map { url in
            root?.contains(url.path) == true ? "- \(url.path)" : "- \(url.path) (outside the project folder)"
        }.joined(separator: "\n")
        model.submit(draft, attachmentList: list, quickChat: quickChat) {
            // Keep any next message that was typed while the database was committing the first.
            guard editedAt == revision, text == draft.body, files == attachments else { return }
            text = ""
            mentions = []
            attachments = []
        }
    }
}
