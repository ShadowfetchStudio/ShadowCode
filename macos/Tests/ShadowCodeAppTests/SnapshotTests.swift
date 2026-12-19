import AppKit
import Foundation
import SwiftUI
import Testing
@testable import ShadowCodeApp
import ShadowCodeKit

/// Renders the main interfaces offscreen, in light and dark, at the default and a compact
/// size, into SHADOWCODE_SHOTS (opt-in). Nothing is shown on screen: each view is hosted in a
/// borderless window placed outside every display and drawn with `cacheDisplay`. Uses an
/// isolated data folder with one project, no agents and no model (first-run states).
/// Limits of this path (macOS 27): the toolbar isn't drawn, a selected sidebar row comes out
/// as a solid bar, and in dark appearance the detail area's background stays light, so dark
/// shots show the sidebar faithfully but not the detail pane.
@MainActor @Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["SHADOWCODE_SHOTS"] != nil))
struct SnapshotTests {
    static let sizes: [(name: String, size: CGSize)] = [("default", CGSize(width: 1180, height: 760)), ("compact", CGSize(width: 820, height: 560))]

    func render(_ view: some View, model: AppModel, size: CGSize, dark: Bool, to url: URL) throws -> Bool {
        let appearance = NSAppearance(named: dark ? .darkAqua : .aqua)!
        // Dynamic colors resolve against the app's and the drawing appearance as well.
        NSApplication.shared.appearance = appearance
        let hosting = NSHostingView(rootView: view
            .environment(model)
            .environment(\.colorScheme, dark ? .dark : .light)
            .preferredColorScheme(dark ? .dark : .light)
            .frame(width: size.width, height: size.height)
            .background(Color(nsColor: .windowBackgroundColor)))
        hosting.appearance = appearance
        // Borderless and placed far outside every display: ordered in (lists and text fields
        // only draw in a window that is), never visible, never key, never activating the app.
        let window = NSWindow(contentRect: CGRect(origin: CGPoint(x: -30_000, y: -30_000), size: size),
                              styleMask: [.borderless], backing: .buffered, defer: false)
        window.appearance = appearance
        window.isReleasedWhenClosed = false
        window.backgroundColor = .windowBackgroundColor
        window.contentView = hosting
        hosting.frame = CGRect(origin: .zero, size: size)
        window.orderBack(nil)
        defer { window.orderOut(nil) }
        for _ in 0..<8 {
            hosting.layoutSubtreeIfNeeded()
            window.displayIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        }
        guard let bitmap = hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds) else { return false }
        appearance.performAsCurrentDrawingAppearance {
            if let ctx = NSGraphicsContext(bitmapImageRep: bitmap) {
                NSGraphicsContext.saveGraphicsState()
                NSGraphicsContext.current = ctx
                NSColor.windowBackgroundColor.setFill()
                NSBezierPath.fill(hosting.bounds)
                NSGraphicsContext.restoreGraphicsState()
            }
            hosting.cacheDisplay(in: hosting.bounds, to: bitmap)
        }
        guard let png = bitmap.representation(using: .png, properties: [:]) else { return false }
        try png.write(to: url)
        window.contentView = nil
        return true
    }

    @Test func mainInterfacesInLightAndDark() async throws {
        let folder = URL(fileURLWithPath: ProcessInfo.processInfo.environment["SHADOWCODE_SHOTS"]!)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        // Keep the disposable library beside the requested output, including
        // when Foundation chooses a different system temporary directory.
        let root = folder.appendingPathComponent("sc-shots-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: root) }
        let project = root.appendingPathComponent("Example Project")
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        let coordinator = try Coordinator(paths: AppPaths(root: root.appendingPathComponent("data")), secrets: MemorySecretStore(),
                                          home: root, llamaServer: nil, adapters: [:])
        let model = AppModel(coordinator: coordinator)
        await model.start()
        do {
            try await renderInterfaces(model: model, project: project, folder: folder)
        } catch {
            await model.shutdown()
            throw error
        }
        await model.shutdown()
    }

    private func renderInterfaces(model: AppModel, project: URL, folder: URL) async throws {
        var written: [String] = []
        func shoot(_ name: String, _ view: some View, sizes: [(String, CGSize)] = Self.sizes) throws {
            for (sizeName, size) in sizes {
                for dark in [false, true] {
                    let file = folder.appendingPathComponent("\(name)-\(sizeName)-\(dark ? "dark" : "light").png")
                    if try render(view, model: model, size: size, dark: dark, to: file) { written.append(file.lastPathComponent) }
                }
            }
        }
        model.selection = nil
        try shoot("welcome", RootView())
        model.openProject(project)
        for _ in 0..<100 where model.currentRoom == nil { try await Task.sleep(for: .milliseconds(50)) }
        try shoot("room", RootView())
        for (name, item) in [("agents", SidebarItem.agents), ("models", .models), ("inbox", .inbox), ("activity", .activity), ("memory", .memory), ("projects", .projects)] {
            model.selection = item
            try await Task.sleep(for: .milliseconds(200))
            try shoot(name, RootView())
        }
        try shoot("settings", SettingsView())
        // Use a separate dummy file. The running test library stays open and untouched.
        let paths = AppPaths(root: project.appendingPathComponent("Example Library"))
        try paths.prepare()
        try Data("Unreadable".utf8).write(to: paths.database)
        let failure = StartupFailure(ShadowError.databaseDamaged("Fixture"), paths: paths, libraryClosed: true)
        try #require(failure.damagedDatabase != nil)
        try shoot("recovery", StartupFailureView(failure),
                  sizes: [Self.sizes[0], ("compact", CGSize(width: 480, height: 360))])
        print("SHOTS \(written.count) images in \(folder.path)")
        #expect(written.count == 10 * Self.sizes.count * 2)
    }
}
