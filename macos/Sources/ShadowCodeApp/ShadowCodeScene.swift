import AppKit
import ShadowCodeKit
import SwiftUI

/// Owns the coordinator for the app's lifetime and stops every helper on quit.
@MainActor
public final class AppDelegate: NSObject, NSApplicationDelegate {
    public var model: AppModel?

    public func application(_ application: NSApplication, open urls: [URL]) {
        guard let model, model.startupFailure == nil else { return }
        for url in urls {
            if (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true {
                model.openProject(url)
            } else if url.pathExtension.lowercased() == "gguf" {
                model.importModelFile(url)
            }
        }
    }

    public func applicationDidBecomeActive(_ notification: Notification) { model?.announcer.cameForward() }

    /// With the menu bar item, closing the window leaves agents working (the item stays).
    public func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        model == nil || model?.startupFailure != nil || !MenuBarSetting.enabled
    }

    public func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let model else { return .terminateNow }
        // A room refresh can trail a dispatch or completion. Check committed work at quit.
        Task { @MainActor in
            guard await model.exports.settle(), await model.settleSubmissions() else {
                sender.reply(toApplicationShouldTerminate: false)
                return
            }
            let count = try? await model.coordinator.inProgressCount()
            if count != 0, !confirmQuit(count) {
                sender.reply(toApplicationShouldTerminate: false)
                return
            }
            do {
                try await model.prepareToQuit()
            } catch {
                sender.reply(toApplicationShouldTerminate: false)
                model.error = UserFacingError(message: "Could not save a draft. ShadowCode stayed open.",
                                              nextStep: error.localizedDescription)
                return
            }
            await model.shutdown {
                await MainActor.run {
                    let alert = NSAlert()
                    alert.alertStyle = .warning
                    alert.messageText = "ShadowCode couldn’t save work in progress."
                    alert.informativeText = "Check that the library drive is connected and has free space, then try again. If you quit now, the latest reply text may be lost."
                    alert.addButton(withTitle: "Try Again")
                    alert.addButton(withTitle: "Quit Without Saving").hasDestructiveAction = true
                    return alert.runModal() == .alertFirstButtonReturn
                }
            }
            sender.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }

    private func confirmQuit(_ count: Int?) -> Bool {
        let alert = NSAlert()
        if let count {
            alert.messageText = "Quit while \(count) \(count == 1 ? "task is" : "tasks are") in progress?"
        } else {
            alert.messageText = "ShadowCode couldn’t check for work in progress. Quit anyway?"
        }
        alert.informativeText = "Running work stops and is marked as interrupted. Unsent messages are paused. Nothing is re-sent automatically when you open ShadowCode again."
        alert.addButton(withTitle: "Quit")
        alert.addButton(withTitle: "Cancel")
        return alert.runModal() == .alertFirstButtonReturn
    }
}

/// Opening the library can fail on the same disk as the temporary directory.
/// Display the problem without opening a second database or starting helpers.
public struct StartupFailure: Error, Sendable {
    let reason: String
    let nextStep: String?
    let folder: URL
    let damagedDatabase: URL?
    /// Candidates ordered by the dates in their filenames, newest first.
    let backups: [LibraryBackup]

    init(_ error: Error, paths: AppPaths, libraryClosed: Bool) {
        folder = paths.root
        let system = error as NSError
        // A locked, full or newer library must stay in place. Never offer
        // a move after the coordinator has opened a connection.
        if libraryClosed, let failure = error as? ShadowError, case .databaseDamaged = failure,
           FileManager.default.fileExists(atPath: paths.database.path) {
            reason = "ShadowCode can’t read this library."
            backups = Store.backups(of: paths.database)
            nextStep = backups.isEmpty
                ? "ShadowCode found no copy here. Restore the data folder from your own backup, or move the unreadable files aside to start fresh."
                : "Restore only a copy you recognize, or move the unreadable files aside to start fresh."
            damagedDatabase = paths.database
            return
        }
        damagedDatabase = nil
        backups = []
        var directory: ObjCBool = false
        if (system.domain == NSCocoaErrorDomain && system.code == NSFileWriteOutOfSpaceError)
            || (system.domain == NSPOSIXErrorDomain && system.code == ENOSPC) {
            reason = "There’s no space to open the ShadowCode library."
            nextStep = "Free space on the disk that holds your ShadowCode library, then reopen ShadowCode."
        } else if FileManager.default.fileExists(atPath: folder.path, isDirectory: &directory), !directory.boolValue {
            reason = "A file is in the way of the ShadowCode data folder."
            nextStep = "Move the file to a safe place, then reopen ShadowCode."
        } else {
            reason = error.localizedDescription
            nextStep = (error as? ShadowError)?.nextStep
        }
    }
}

/// What the damage screen can do. Each action keeps the unreadable files.
@MainActor @Observable
final class LibraryRecovery {
    enum Result: Equatable {
        case restored(kept: String)
        case movedAside(String)
        case failed(String)
    }

    /// The damage screen has no app model, so it has an announcer of its own.
    let announcer = Announcer()
    private let database: URL?
    private(set) var backups: [LibraryBackup]
    private(set) var result: Result?
    /// Why the last attempt to restore changed nothing.
    private(set) var note: String?

    init(_ failure: StartupFailure) { database = failure.damagedDatabase; backups = failure.backups }

    var canMoveAside: Bool { database != nil && result == nil }
    /// The newest copy that hasn't turned out to be unusable.
    var backup: LibraryBackup? { result == nil ? backups.first : nil }

    private static func explanation(_ error: Error) -> String {
        let step = (error as? ShadowError)?.nextStep
        return error.localizedDescription + (step.map { " " + $0 } ?? "")
    }

    func restore(_ backup: LibraryBackup, using restoreCopy: (LibraryBackup, URL) throws -> URL = Store.restoreBackup) {
        guard let database, result == nil else { return }
        defer { announceResult() }
        do {
            result = .restored(kept: try restoreCopy(backup, database).lastPathComponent)
            note = nil
        } catch {
            if case ShadowError.incompleteRepair = error {
                result = .failed(Self.explanation(error))
            } else if FileManager.default.fileExists(atPath: database.path) {
                // Only a rejection before repair began can establish that the library is unchanged.
                let status: String
                if case ShadowError.rejectedBackup = error {
                    backups.removeAll { $0 == backup }
                    status = "The library was not changed. "
                } else {
                    status = ""
                }
                note = "The file \(backup.url.lastPathComponent) couldn’t be restored. \(status)\(Self.explanation(error))"
            } else {
                result = .failed("Couldn’t restore the copy. \(Self.explanation(error))")
            }
        }
    }

    func moveAside() {
        guard let database, result == nil else { return }
        defer { announceResult() }
        do {
            result = .movedAside(try Store.quarantineDatabase(at: database).lastPathComponent)
        } catch {
            result = .failed("Couldn’t move the database. \(Self.explanation(error))")
        }
    }

    private func announceResult() {
        switch result {
        case .restored: announcer.announce("Copy restored. Quit and reopen ShadowCode to use it.")
        case .movedAside: announcer.announce("Backup saved. Quit and reopen ShadowCode to start with a new library.")
        case .failed(let message): announcer.announce(message)
        case nil: announcer.announce(note ?? "")
        }
    }

    static func date(_ backup: LibraryBackup) -> String { backup.madeAt.formatted(date: .abbreviated, time: .shortened) }

    static func source(_ backup: LibraryBackup) -> String {
        let marker = backup.hasBackupMarker ? "Backup marker present." : "No backup marker detected."
        return marker + " Origin unverified. The date comes from the filename. ShadowCode checks the file’s format when you restore it."
    }
}

@MainActor
public enum AppBootstrap {
    /// Ends a start that `AppPaths.standard` refuses: one line on standard error, then exit
    /// status 2. The program calls this before anything else, so SwiftUI and AppKit don't
    /// exist yet: a refused start has read and written no setting and opened no library.
    public static func checkStart() {
        do { _ = try AppPaths.standard() } catch { refuse(error) }
    }

    /// The one line a refused start prints.
    static func refusal(_ error: Error) -> String {
        let step = (error as? ShadowError)?.nextStep.map { " " + $0 } ?? ""
        return "ShadowCode: " + error.localizedDescription + step
    }

    private static func refuse(_ error: Error) -> Never {
        FileHandle.standardError.write(Data((refusal(error) + "\n").utf8))
        exit(2)
    }

    public static func makeModel(bundleID: String? = Bundle.main.bundleIdentifier,
                                 environment: [String: String] = ProcessInfo.processInfo.environment,
                                 accountHome: URL? = AppPaths.accountHome) -> Result<AppModel, StartupFailure> {
        let paths: AppPaths
        // `checkStart` has already ended such a start. Never go on with another folder.
        do { paths = try AppPaths.standard(bundleID: bundleID, environment: environment, accountHome: accountHome) } catch { refuse(error) }
        let home = agentHome(bundleID: bundleID, environment: environment, accountHome: accountHome, library: paths)
        let opened = open(paths: paths, secrets: secretStore(bundleID: bundleID, environment: environment), home: home)
        if case .success = opened, home == paths.testHome {
            try? FileManager.default.createDirectory(at: home, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        }
        return opened
    }

    /// The home folder agents run in, which decides whose sign-in they use: HOME, as given to
    /// the app. A test build, or a copy without an identifier (`swift run`), whose HOME is the
    /// person's own, or isn't known to be another folder, uses one inside its library instead.
    /// There it finds none of the agents set up in the person's home, and an agent that keeps
    /// its sign-in at home is signed out.
    static func agentHome(bundleID: String?, environment: [String: String], accountHome: URL?, library: AppPaths) -> URL {
        let given = environment["HOME"].map { URL(fileURLWithPath: $0) }
        // A copy with another identifier may be someone's own app, made from this source.
        let isDevelopment = bundleID.map { $0.isEmpty || $0.hasSuffix(".test") } ?? true
        guard isDevelopment else { return given ?? URL(fileURLWithPath: NSHomeDirectory()) }
        guard let given, environment["HOME"]?.hasPrefix("/") == true, let accountHome, !AppPaths.isSame(given, accountHome) else {
            return library.testHome
        }
        return given
    }

    /// Where this copy keeps agent keys and tokens: the login Keychain, under the copy's own
    /// identifier. A test build that was given a private library keeps them in memory
    /// instead. The Keychain belongs to the person's account and does not move with the
    /// library, so such a run would otherwise leave its keys there under the test name.
    static func secretStore(bundleID: String?, environment: [String: String]) -> SecretStore {
        if bundleID?.hasSuffix(".test") == true, environment["SHADOWCODE_HOME"] != nil { return MemorySecretStore() }
        // An empty identifier counts as none, as it does for the library.
        return Keychain(service: bundleID.flatMap { $0.isEmpty ? nil : $0 } ?? "com.shadowfetch.shadowcode.dev")
    }

    static func open(paths: AppPaths, secrets: SecretStore, home: URL) -> Result<AppModel, StartupFailure> {
        do {
            let coordinator = try Coordinator(paths: paths, secrets: secrets, home: home, locksLibrary: true)
            return .success(AppModel(coordinator: coordinator))
        } catch {
            return .failure(StartupFailure(error, paths: paths, libraryClosed: true))
        }
    }
}

/// Pages the Help menu opens in the browser. ShadowCode never loads them itself.
enum HelpLink: CaseIterable {
    case releaseNotes, updates, problem

    var title: String {
        switch self {
        case .releaseNotes: "Release Notes"
        case .updates: "Download Updates"
        case .problem: "Report a Problem"
        }
    }

    var url: URL {
        let project = URL(string: "https://github.com/ShadowfetchStudio/ShadowCode")!
        return switch self {
        case .releaseNotes: project.appending(path: "blob/main/CHANGELOG.md")
        case .updates: project.appending(path: "releases")
        case .problem: URL(string: project.absoluteString + "/blob/main/README.md#get-help")!
        }
    }
}

/// Menu bar commands. Everything here also has a visible control, except the Help links.
public struct ShadowCodeCommands: Commands {
    let model: AppModel

    public init(model: AppModel) { self.model = model }

    public var body: some Commands {
        // SwiftUI's own Quit item does nothing while a sheet is open (seen on macOS 27 with the
        // setup and Add Agent sheets: applicationShouldTerminate is never asked). This one
        // closes sheets and asks AppKit, so ⌘Q always reaches the quit path (see `AppModel.quit`).
        CommandGroup(replacing: .appTermination) {
            Button("Quit \(Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String ?? "ShadowCode")") { model.quit() }
                .keyboardShortcut("q", modifiers: .command)
        }
        CommandGroup(replacing: .newItem) {
            Button("New Conversation…") { model.roomEditor = .create(workspaceID: model.currentWorkspace?.id) }
                .keyboardShortcut("n", modifiers: .command)
            Button("Open Project Folder…") { model.chooseProjectFolder() }.keyboardShortcut("o", modifiers: .command)
            Divider()
            Button("Add Agent…") { model.showAddAgent = true }.keyboardShortcut("a", modifiers: [.command, .shift])
            Button("Set Up Agents…") { model.showOnboarding = true }
            Button(model.bridge.isConnected ? "T3 Code Connection…" : "Connect T3 Code…") { model.bridge.openConnect() }
        }
        CommandGroup(after: .undoRedo) {
            // No shortcut: Command-Z always belongs to the text being edited.
            Button("Undo Delete Room") { model.undoDelete() }
                .disabled(model.pendingDeletion == nil)
        }
        CommandGroup(after: .textEditing) {
            Button("Find in Conversation…") { model.showFind = true }
                .keyboardShortcut("f", modifiers: .command)
                .disabled(model.currentRoom == nil)
            Button("Search Everything…") { model.showCommandPalette = true }.keyboardShortcut("k", modifiers: .command)
        }
        CommandGroup(replacing: .sidebar) {
            Button(model.sidebarVisible ? "Hide Sidebar" : "Show Sidebar") { model.sidebarVisible.toggle() }
                .keyboardShortcut("0", modifiers: .command)
                .disabled(model.presentationMode)
            Button(model.inspectorVisible ? "Hide Inspector" : "Show Inspector") { model.inspectorVisible.toggle() }
                .keyboardShortcut("i", modifiers: [.command, .shift])
                .disabled(!model.canToggleInspector)
            Button(model.presentationMode ? "Exit Presentation Mode" : "Presentation Mode") { model.presentationMode.toggle() }
                .keyboardShortcut("p", modifiers: [.command, .option])
            Divider()
            Button("Inbox") { model.selection = .inbox }.keyboardShortcut("1", modifiers: [.command, .option])
            Button("Activity") { model.selection = .activity }.keyboardShortcut("2", modifiers: [.command, .option])
            Button("Agents") { model.selection = .agents }.keyboardShortcut("3", modifiers: [.command, .option])
            Button("Models") { model.selection = .models }.keyboardShortcut("4", modifiers: [.command, .option])
            Button("Memory") { model.selection = .memory }.keyboardShortcut("5", modifiers: [.command, .option])
            Button("Projects") { model.selection = .projects }.keyboardShortcut("6", modifiers: [.command, .option])
                .disabled(model.workspaces.isEmpty)
            Button("Mission Control") { model.selection = .missionControl }.keyboardShortcut("7", modifiers: [.command, .option])
                .disabled(!model.bridge.isConnected)
            Divider()
        }
        CommandMenu("Room") {
            Button("Focus Message Field") { model.composerFocusToken += 1 }.keyboardShortcut("l", modifiers: .command)
                .disabled(model.currentRoom == nil)
            Button("Stop") { model.stopCurrentRoom() }.keyboardShortcut(".", modifiers: .command)
                .disabled(!model.activeTaskInRoom)
            Button(model.currentRoom?.paused == true ? "Resume Room" : "Pause Room") { model.togglePause() }
                .keyboardShortcut("p", modifiers: [.command, .shift])
                .disabled(model.currentRoom == nil)
            Divider()
            Button("Edit Room…") { if let room = model.currentRoom { model.roomEditor = .edit(room) } }
                .keyboardShortcut("e", modifiers: [.command, .shift])
                .disabled(model.currentRoom == nil)
            Button(model.currentRoom?.isPinned == true ? "Unpin Room" : "Pin Room") {
                if let room = model.currentRoom { model.setPinned(!room.isPinned, room: room) }
            }
            .disabled(model.currentRoom == nil)
            Button("Duplicate Setup") { if let room = model.currentRoom { model.duplicate(room) } }
                .disabled(model.currentRoom == nil)
            Button(model.currentRoom?.isArchived == true ? "Restore Room" : "Archive Room") {
                if let room = model.currentRoom { model.setArchived(!room.isArchived, room: room) }
            }
            .disabled(model.currentRoom == nil)
            Menu("Export") {
                Button("Markdown…") { if let room = model.currentRoom { model.export(room, format: .markdown) } }
                Button("JSON…") { if let room = model.currentRoom { model.export(room, format: .json) } }
            }
            .disabled(model.currentRoom == nil)
        }
        CommandGroup(after: .windowArrangement) {
            Divider()
            Button("Quick Chat") { QuickChatController.shared.toggle(model: model) }
            Button("ShadowCode Window") { model.showMainWindow() }
        }
        CommandGroup(replacing: .help) {
            Button("ShadowCode Help") {
                NSWorkspace.shared.open(URL(fileURLWithPath: Bundle.main.path(forResource: "Help", ofType: "html") ?? "/"))
            }
            .disabled(Bundle.main.path(forResource: "Help", ofType: "html") == nil)
            Divider()
            ForEach(HelpLink.allCases, id: \.self) { link in
                Button(link.title) { NSWorkspace.shared.open(link.url) }
            }
        }
    }
}
