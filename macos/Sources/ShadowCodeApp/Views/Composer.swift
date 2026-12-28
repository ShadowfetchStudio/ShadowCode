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
    var canTakeFocus: @MainActor () -> Bool
    var onKey: (ComposerKey) -> Bool

    static let minTextHeight: CGFloat = 22
    static let maxTextHeight: CGFloat = 130

    // The draft can finish loading before the native view joins its window.
    // Keep a single pending request until AppKit can actually give it focus.
    final class MessageField: NSTextView {
        private var pendingFocus: (@MainActor () -> Bool)?

        func requestFocus(when allowed: @escaping @MainActor () -> Bool) {
            pendingFocus = allowed
            scheduleFocus()
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            scheduleFocus()
        }

        private func scheduleFocus() {
            guard window != nil, pendingFocus != nil else { return }
            DispatchQueue.main.async { [weak self] in
                guard let self, let window = self.window, let allowed = self.pendingFocus else { return }
                self.pendingFocus = nil
                if allowed() { window.makeFirstResponder(self) }
            }
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSScrollView {
        #if SHADOWCODE_ROOM_PROBE
        RoomTrace.mark("composerCreate.begin")
        defer { RoomTrace.mark("composerCreate.end") }
        #endif
        let scroll = MessageField.scrollableTextView()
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
        // A restored draft can already be present when the editor is created.
        if !text.isEmpty {
            DispatchQueue.main.async { [coordinator = context.coordinator] in coordinator.measure() }
        }
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        context.coordinator.parent = self
        guard let textView = scroll.documentView as? MessageField else { return }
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
            // Check Find at delivery time, not when the field was created.
            textView.requestFocus(when: canTakeFocus)
        }
    }

    @MainActor final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: ComposerTextView
        weak var textView: NSTextView?
        var focusToken: Int?

        init(_ parent: ComposerTextView) {
            self.parent = parent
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

    /// A typo edit must not transfer an existing selection to a new owner
    /// of the same name. Retain unresolved IDs for the final dispatch check.
    static func retained(_ ids: [String], from previous: String, to edited: String, agents: [AgentRecord]) -> [String] {
        guard !ids.isEmpty, edited.contains("@") else { return [] }
        let current = stillMentioned(ids, in: edited, agents: agents)
        guard current.count != ids.count else { return current }
        // Typing the next word after a pick can form a different agent’s
        // longer name. Keep the original pick for validation at dispatch.
        let retained = ids.filter { id in
            guard !current.contains(id), let agent = agents.first(where: { $0.id == id }) else { return true }
            return !Coordinator.addressed(edited, mentions: [], agents: [agent]).isEmpty
        }
        let old = Set(Coordinator.addressed(previous, mentions: [], agents: agents).map(\.id))
        let new = Set(Coordinator.addressed(edited, mentions: [], agents: agents).map(\.id))
        guard new.isEmpty || !old.isDisjoint(with: new) else { return retained }
        return ids.filter { retained.contains($0) || !old.contains($0) }
    }
}

struct ComposerView: View {
    @Environment(AppModel.self) private var model
    let room: Room
    /// The quick chat panel sends through its own path and keeps no draft (the main
    /// window's composer owns the room's draft).
    var quickChat = false
    var focusToken: Int?
    var readDraft: @MainActor (AppModel, String) async throws -> Draft? = { try await $0.roomDraft($1) }
    private enum DraftState { case loading, ready, failed }
    private struct DraftRequest: Equatable {
        let sending: Bool
        let attempt: Int
    }
    @State private var draftState = DraftState.loading
    @State private var draftAttempt = 0
    @Environment(\.approvalCovered) private var inspectorCoversComposer
    private var canEdit: Bool { quickChat || draftState == .ready }
    @State private var text = ""
    @State private var showingRecipients = false
    @State private var reviewingSend = false
    // A preview is not consent to send, nor is it a picker selection.
    @State private var inspectedIDs: Set<String>?
    @State private var caret = 0
    @State private var requestedCaret: Int?
    @State private var textHeight = ComposerTextView.minTextHeight
    @State private var mentions: [String] = []
    @State private var attachments: [URL] = []
    /// Attached files that are no longer where they were.
    @State private var missing: Set<URL> = []
    @State private var highlightedID: String?
    @State private var dismissedQuery: String?
    @State private var editedAt: Date?
    private var submission: AppModel.Submission? { model.submission(in: room.id, quickChat: quickChat) }
    private var delayed: Bool { submission?.delayed == true }
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var contrast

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
        canEdit && submission == nil && !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !room.agentIDs.isEmpty && !room.isArchived
    }

    private var editor: some View {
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
                            .foregroundStyle(.hintInk)
                            .padding(.leading, 2).padding(.top, 3)
                            .accessibilityHidden(true)
                            .allowsHitTesting(false)
                    }
                    // Passing the actor-isolated method directly crashes Swift 6.1.2 during IR generation.
                    ComposerTextView(text: Binding(get: { text }, set: { updateText($0) }), caret: $caret,
                                     height: $textHeight, requestedCaret: $requestedCaret,
                                     placeholder: placeholder, focusToken: focusToken ?? model.composerFocusToken,
                                     canTakeFocus: { [model, quickChat, inspectorCoversComposer] in
                                         quickChat || (!inspectorCoversComposer && !model.findHasFocusPriority)
                                     }, onKey: handle)
                        .frame(height: fieldHeight)
                }
                if !room.isArchived && !room.agentIDs.isEmpty {
                    Button("Recipients") {
                        reviewingSend = false
                        if !showingRecipients {
                            let preview = RecipientPreview(draft: draft(at: editedAt ?? .now), room: room, model: model)
                            remember(preview.recipients, for: preview.draft)
                        }
                        showingRecipients.toggle()
                    }
                        .buttonStyle(.borderless)
                        .controlSize(.small)
                        .fixedSize()
                        .keyboardShortcut("r", modifiers: [.command, .option])
                        .help("Check who gets a task and how to share another agent’s reply (⌥⌘R)")
                        .accessibilityLabel("Recipients")
                        .accessibilityHint("Check who gets a task and how to share another agent’s reply.")
                        .popover(isPresented: $showingRecipients) {
                            RecipientPreview(draft: draft(at: editedAt ?? .now), room: room, model: model,
                                             inspectedIDs: inspectedIDs, confirm: reviewingSend ? { ids in send(confirmed: ids) } : nil)
                        }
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
    }

    var body: some View {
        // An empty editor would let input or an attachment replace an unseen
        // draft. Wait for a successful read, including a confirmed empty result.
        VStack {
            if canEdit {
                editor
            } else {
                HStack {
                    if draftState == .failed {
                        Label("Couldn’t load the draft.", systemImage: "exclamationmark.triangle")
                        Spacer()
                        Button("Retry Loading Draft") { draftAttempt += 1 }
                    } else {
                        Text("Loading draft…").foregroundStyle(.secondary)
                        Spacer()
                    }
                }
                .padding(10)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        // As tall as its content: the field, the attachments and the suggestions each have a limit.
        .frame(minHeight: Layout.composerHeight.min, alignment: .bottom)
        .task(id: attachments) {
            let files = attachments
            let gone = await Task.detached { Set(files.filter { !FileManager.default.fileExists(atPath: $0.path) }) }.value
            if files == attachments { missing = gone }
        }
        .task(id: DraftRequest(sending: submission != nil, attempt: draftAttempt)) {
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
        // A new query starts at the top. Keep the current agent through
        // participant changes if they still match, even if their row moves.
        .onChange(of: MentionOptions(query: mention?.query, ids: suggestions.map(\.id))) { old, new in
            let agents = suggestions
            let index = old.query == new.query ? selection(in: agents) : agents.indices.first
            let selected = index.map { agents[$0] }
            guard old.ids != new.ids || highlightedID != selected?.id else { return }
            highlightedID = selected?.id
            model.announcer.announceLatest(selected.map { "\(agents.count) \(agents.count == 1 ? "agent" : "agents"), \(suggestionName($0, directory: model.agents))" }, key: "mentions")
        }
        .onDisappear {
            guard !quickChat, editedAt != nil else { return }
            let id = room.id
            model.perform { try await model.flushDraft(id) }
        }
    }

    /// Attachments take their row from a long draft, so the whole stays within its limit.
    private var fieldHeight: CGFloat { min(textHeight, ComposerTextView.maxTextHeight - (attachments.isEmpty ? 0 : 30)) }

    /// What is left for the suggestions above the field.
    private var suggestionHeight: CGFloat {
        Layout.composerHeight.max + 120 - (fieldHeight + 40) - (attachments.isEmpty ? 0 : 30) - 40
    }

    private struct MentionOptions: Equatable {
        let query: String?
        let ids: [String]
    }

    private func selection(in agents: [AgentRecord]) -> Int? {
        agents.firstIndex { $0.id == highlightedID } ?? agents.indices.first
    }

    var suggestionList: some View {
        let agents = suggestions
        let selected = selection(in: agents)
        return VStack(alignment: .leading, spacing: 0) {
            ScrollViewReader { reader in
                FittedScroll(maxHeight: suggestionHeight, estimate: CGFloat(agents.count) * 26) {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(agents.enumerated()), id: \.element.id) { index, agent in
                            suggestion(agent, chosen: index == selected, directory: model.agents)
                        }
                    }
                }
                .onChange(of: selected) { if let selected { reader.scrollTo(agents[selected].id) } }
            }
            Text("↑↓ to choose, Return to insert, Escape to close").font(.caption2).foregroundStyle(.hintInk).padding(.horizontal, 8)
        }
        .padding(6)
        .frame(maxWidth: 320, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.separator))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Mention suggestions")
    }

    private func suggestionName(_ agent: AgentRecord, directory: [AgentRecord]) -> String {
        let namesakes = directory.filter {
            room.agentIDs.contains($0.id) && $0.name.caseInsensitiveCompare(agent.name) == .orderedSame
        }
        guard namesakes.count > 1 else { return agent.name }
        let siblings = namesakes.filter { $0.kind == agent.kind }
        let label = "\(agent.name) · \(agent.kind.displayName)"
        guard siblings.count > 1, let index = siblings.firstIndex(where: { $0.id == agent.id }) else { return label }
        return "\(label) · \(index + 1) of \(siblings.count)"
    }

    func suggestion(_ agent: AgentRecord, chosen: Bool, directory: [AgentRecord]) -> some View {
        Button { insert(agent) } label: {
            HStack(spacing: 8) {
                Image(systemName: "checkmark")
                    .font(.body.bold()).foregroundStyle(.primary)
                    .frame(width: 16).opacity(chosen ? 1 : 0)
                    .accessibilityHidden(true)
                AgentAvatar(agent, size: 18).accessibilityHidden(true)
                Text(suggestionName(agent, directory: directory))
                if !agent.role.isEmpty { Text(agent.role).foregroundStyle(.secondary).lineLimit(1) }
                Spacer()
            }
            .padding(.horizontal, 8).padding(.vertical, 4)
            .background(chosen ? Color.accentColor.opacity(0.18) : .clear, in: RoundedRectangle(cornerRadius: 5))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }

    /// Add one parent at a time only where names still collide. Keep account
    /// and volume names private, and number ties that have no safe suffix.
    static func attachmentNames(_ files: [URL]) -> [String] {
        var names = files.map(\.lastPathComponent)
        guard files.count > 1 else { return names }
        func collisions() -> [[Int]] {
            Dictionary(grouping: names.indices) { names[$0].lowercased() }.values.filter { $0.count > 1 }
        }
        var groups = collisions()
        guard !groups.isEmpty else { return names }
        var parents: [ArraySlice<String>] = files.map { url in
            let parts = url.pathComponents.dropFirst().dropLast()
            // Do not include the root, a home directory or a mounted volume.
            if let root = parts.lastIndex(where: { ["users", "volumes", "home"].contains($0.lowercased()) }) {
                return parts[root...].dropFirst(2)
            }
            return parts
        }
        while !groups.isEmpty {
            for group in groups {
                if group.allSatisfy({ parents[$0].isEmpty }) {
                    for i in group { names[i] += " (attachment \(i + 1))" }
                } else {
                    for i in group {
                        if let folder = parents[i].popLast() { names[i] = folder + "/" + names[i] }
                    }
                }
            }
            groups = collisions()
        }
        return names
    }

    var attachmentChips: some View {
        let names = Self.attachmentNames(attachments)
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack {
                ForEach(Array(attachments.enumerated()), id: \.element) { index, url in
                    let name = names[index]
                    let gone = missing.contains(url)
                    Button { setAttachments(attachments.filter { $0 != url }) } label: {
                        HStack(spacing: 4) {
                            Image(systemName: gone ? "exclamationmark.triangle" : "doc")
                            Text(verbatim: name).lineLimit(1)
                            if gone { Text("Missing").foregroundStyle(.warningInk) }
                            Image(systemName: "xmark.circle.fill")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        // Increase Contrast makes the full fill a middle grey, on which no colour reads well.
                        .background(.quaternary.opacity(contrast == .increased ? 0.4 : 1), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .help(gone ? "\(name) was moved or deleted. Click to remove it." : "Remove \(name)")
                    .accessibilityLabel("Remove attachment \(name)")
                    .accessibilityValue(gone ? "Missing" : "")
                }
            }
        }
    }

    func handle(_ key: ComposerKey) -> Bool {
        let agents = suggestions
        let selected = selection(in: agents)
        switch key {
        case .submit, .tab:
            if let selected { insert(agents[selected]); return true }
            if key == .submit { send(); return true }
            return false
        case .up, .down:
            guard let index = selected else { return false }
            let next = agents[(index + (key == .up ? -1 : 1) + agents.count) % agents.count]
            highlightedID = next.id
            model.announcer.announceLatest(suggestionName(next, directory: model.agents), key: "mentions")
            return true
        case .escape:
            guard !agents.isEmpty else { return false }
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
        setAttachments(attachments + panel.urls.filter { !attachments.contains($0) })
    }

    func setAttachments(_ files: [URL]) {
        guard canEdit else { return }
        attachments = files
        stageChanges()
    }

    private func stageChanges() {
        // Editing a reviewed room-wide message is not consent to add new
        // members. Only discard the review when the draft is cleared.
        if text.isEmpty && attachments.isEmpty { inspectedIDs = nil }
        editedAt = quickChat ? .now : model.stageDraft(draft(at: .now))
        if !quickChat, let editedAt, let inspectedIDs {
            model.rememberRecipients(inspectedIDs, for: draft(at: editedAt))
        }
    }

    private func remember(_ recipients: [AgentRecord]?, for draft: Draft) {
        let ids = Set(recipients?.map(\.id) ?? [])
        inspectedIDs = ids
        if !quickChat { model.rememberRecipients(ids, for: draft) }
    }

    func draft(at date: Date) -> Draft {
        Draft(roomID: room.id, body: text, mentions: mentions, attachments: attachments.map(\.path), updatedAt: date)
    }

    func updateText(_ value: String) {
        guard canEdit else { return }
        if !mentions.isEmpty {
            mentions = MentionQuery.retained(mentions, from: text, to: value, agents: model.roomAgents(room))
        }
        text = value
        stageChanges()
    }

    func loadDraft() async {
        draftState = .loading
        do {
            let result = try await readDraft(model, room.id)
            guard !Task.isCancelled, room.id == model.currentRoom?.id, editedAt == nil else { return }
            draftState = .ready
            guard let draft = result else { return }
            inspectedIDs = model.inspectedRecipients(for: draft)
            // Typed names have no persistent ID. After reopening a draft we
            // cannot distinguish a departed @name from a room-wide message.
            if inspectedIDs == nil, draft.mentions.isEmpty, draft.body.contains("@") {
                inspectedIDs = []
            }
            text = draft.body
            mentions = draft.mentions
            attachments = draft.attachments.map { URL(fileURLWithPath: $0) }
            editedAt = draft.updatedAt
            requestedCaret = (draft.body as NSString).length
        } catch {
            guard !Task.isCancelled, room.id == model.currentRoom?.id, editedAt == nil else { return }
            draftState = .failed
            model.error = UserFacingError(error)
        }
    }

    func send(confirmed: Set<String>? = nil) {
        guard canSend else { return }
        let draft = draft(at: editedAt ?? .now)
        var expected = confirmed
        if confirmed == nil, !mentions.isEmpty || text.contains("@") || inspectedIDs != nil,
           (try? Limits.message(text)) != nil {
            let preview = RecipientPreview(draft: draft, room: room, model: model, inspectedIDs: inspectedIDs)
            let resolution = preview.resolution
            guard let resolution, resolution.reason == nil else {
                if inspectedIDs == nil { remember(resolution?.recipients, for: draft) }
                reviewingSend = true
                showingRecipients = true
                return
            }
            expected = Set(resolution.recipients.map(\.id))
        }
        let revision = editedAt
        let files = attachments
        let root = model.workspaces.first { $0.id == room.workspaceID }.map { PathGuard(root: URL(fileURLWithPath: $0.rootPath)) }
        let list = files.map { url in
            "- \(url.path)" + (root?.contains(url.path) == true ? "" : " (outside the project folder)") + (missing.contains(url) ? " (file not found)" : "")
        }.joined(separator: "\n")
        model.submit(draft, attachmentList: list, quickChat: quickChat, expectedRecipients: expected) {
            // Keep any next message that was typed while the database was committing the first.
            guard editedAt == revision, text == draft.body, files == attachments else { return }
            text = ""
            inspectedIDs = nil
            mentions = []
            attachments = []
        }
    }
}

/// Read the same draft and resolved mentions as Send, without changing the
/// message, copying anything to the clipboard or opening an agent session.
struct RecipientPreview: View {
    @Environment(\.dismiss) private var dismiss
    let draft: Draft
    let room: Room
    let model: AppModel
    var inspectedIDs: Set<String>? = nil
    var confirm: ((Set<String>) -> Void)? = nil

    var needsConfirmation: Bool { resolution?.reason != nil }
    var recipients: [AgentRecord]? { resolution?.recipients }

    // Match dispatch order, including namesake labels. A nil result means
    // that membership or a name cannot be resolved, not "send to everyone".
    private var agents: [AgentRecord] {
        model.agents.filter { room.agentIDs.contains($0.id) }
    }

    var resolution: (recipients: [AgentRecord], reason: String?)? {
        let members = agents
        let ids = Set(members.map(\.id))
        guard room.id == draft.roomID, !members.isEmpty, ids == Set(room.agentIDs),
              Set(draft.mentions).isSubset(of: ids) else { return nil }
        let prompt = draft.body.trimmingCharacters(in: .whitespacesAndNewlines)
        guard prompt.count <= Limits.messageCharacters,
              let addressed = try? Coordinator.resolvedAddresses(prompt, mentions: draft.mentions, agents: members) else { return nil }
        let targets = addressed.isEmpty ? members : addressed
        if let inspectedIDs, inspectedIDs != Set(targets.map(\.id)) {
            if inspectedIDs.isEmpty {
                return (targets, "Check who will receive this message before sending. A name may have changed.")
            }
            return (targets, "The recipients changed after you checked them. Review the new list before sending.")
        }
        if draft.mentions.isEmpty {
            return (targets, addressed.count > 1 ? "This message names several agents. Check quoted and pasted names before sending." : nil)
        }
        let added = addressed.contains { !draft.mentions.contains($0.id) }
        return (targets, added ? "The message names more agents than you picked. Check who will receive it." : nil)
    }

    private func label(for agent: AgentRecord, among members: [AgentRecord]) -> String {
        let location = switch model.coordinator.adapter(agent.kind).profile.locality {
        case .local: "Local model"
        case .remote: "Online"
        case .both: "Local or online"
        }
        let matches = members.filter { $0.kind == agent.kind && $0.name.caseInsensitiveCompare(agent.name) == .orderedSame }
        let name = "\(agent.name) · \(agent.kind.displayName) · \(location)"
        guard matches.count > 1, let index = matches.firstIndex(where: { $0.id == agent.id }) else { return name }
        return "\(name) · \(index + 1) of \(matches.count)"
    }

    var body: some View {
        let audience = resolution
        VStack(alignment: .leading, spacing: 10) {
            Text("Recipients and sharing").font(.headline).accessibilityAddTraits(.isHeader)
            FittedScroll(maxHeight: 338, estimate: 268) { details(audience) }
            HStack {
                Spacer()
                if let confirm, let recipients = audience?.recipients {
                    Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                    Button(recipients.count == 1 ? "Send to 1 agent" : "Send to \(recipients.count) agents") {
                        dismiss()
                        confirm(Set(recipients.map(\.id)))
                    }
                    .buttonStyle(.borderedProminent)
                } else {
                    Button("Done") { dismiss() }.keyboardShortcut(.cancelAction)
                }
            }
        }
        .font(.callout)
        .padding(16)
        .frame(width: 350)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func details(_ audience: (recipients: [AgentRecord], reason: String?)?) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if let recipients = audience?.recipients {
                let members = agents
                if let reason = audience?.reason {
                    Text(reason)
                        .foregroundStyle(.warningInk)
                }
                Text(recipients.count == members.count ? "Everyone in this room (\(recipients.count))" : "Who gets a task (\(recipients.count))")
                    .font(.subheadline.weight(.medium))
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(recipients) { agent in Text(verbatim: label(for: agent, among: members)) }
                }
                if recipients.contains(where: { target in
                    members.contains { $0.id != target.id && $0.name.caseInsensitiveCompare(target.name) == .orderedSame }
                }) {
                    Text("Agents share a name. Check the selected agent and provider before sending.")
                        .foregroundStyle(.warningInk)
                }
                if !draft.attachments.isEmpty {
                    Text("Your message includes the full paths of attached files.")
                }
                if recipients.contains(where: { $0.kind == .grokBot }) {
                    Text("Grok Bot’s webhook receives your message and delivery instructions with a result folder path. ShadowCode adds no room history or workspace memory to this request.")
                }
            } else if draft.body.trimmingCharacters(in: .whitespacesAndNewlines).count > Limits.messageCharacters {
                Text("Shorten your message to \(Limits.messageCharacters.formatted()) characters or fewer to check recipients.")
                    .foregroundStyle(.warningInk)
            } else {
                Text("A participant is missing or a name has changed or is ambiguous. Check the room and pick one agent per name from the @ list.")
                    .foregroundStyle(.warningInk)
            }
            Divider()
            Text("An ongoing session can miss other agents’ replies. Paste the relevant words and @mention the reviewer.")
            Text("Check pasted @names too. Without a recognized mention, everyone in the room gets a task.")
            Text("Mentions don’t make messages private. New sessions may receive recent history from this version. Online agents may share context with their providers.")
        }
    }
}
