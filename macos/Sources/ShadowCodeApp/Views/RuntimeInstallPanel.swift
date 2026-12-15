import AppKit
import ShadowCodeKit
import SwiftUI

/// Install for an agent with a pinned official release: says what it downloads, from where and
/// how big, then downloads only after the click, checks the size and published checksum, and
/// unpacks into ShadowCode's own folder. "Use My Archive…" does the same from a copy the person
/// already has. `compact` is the onboarding row's version (buttons only, details on hover).
struct RuntimeInstallPanel: View {
    @Environment(AppModel.self) private var model
    let release: RuntimeRelease
    var compact = false
    let done: () -> Void

    private var state: RuntimeInstallState? { model.runtimeInstalls[release.kind] }
    private var size: String { ByteCountFormatter.string(fromByteCount: release.sizeBytes, countStyle: .file) }
    private var summary: String {
        "Downloads \(release.name) \(release.version) (\(size)) from its official release, checks it against the published checksum, and installs it in ShadowCode's own folder. Your own \(release.name) setup isn't touched."
    }

    var body: some View {
        if compact { compactBody } else { fullBody }
    }

    private var fullBody: some View {
        VStack(alignment: .leading, spacing: 8) {
            Divider().padding(.vertical, 4)
            Text("Install \(release.name)").font(.headline)
            Text(summary).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            if let state {
                status(state)
            } else {
                HStack {
                    Button("Install \(release.name) \(release.version)") { install(nil) }
                        .buttonStyle(.borderedProminent)
                        .help(release.source)
                    Button("Use My Archive…") { chooseArchive() }
                        .help("Choose a copy of \(release.fileName) you already downloaded. It must match the same checksum.")
                }
            }
            DisclosureGroup("Source and checksum") {
                VStack(alignment: .leading, spacing: 2) {
                    Text(release.url.absoluteString).font(.caption2).textSelection(.enabled)
                    Text("SHA-256 \(release.sha256)").font(.system(.caption2, design: .monospaced)).textSelection(.enabled)
                    Text(release.source).font(.caption2).foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
            }
            .font(.caption)
        }
    }

    @ViewBuilder private var compactBody: some View {
        if let state {
            status(state).frame(maxWidth: 220, alignment: .trailing)
        } else {
            VStack(alignment: .trailing, spacing: 4) {
                Button("Install (\(size))") { install(nil) }
                    .buttonStyle(.borderedProminent)
                    .help(summary)
                    .accessibilityHint(summary)
                Button("Use My Archive…") { chooseArchive() }.controlSize(.small)
            }
        }
    }

    @ViewBuilder private func status(_ state: RuntimeInstallState) -> some View {
        if let failure = state.failure {
            VStack(alignment: .leading, spacing: 4) {
                Label(failure.message, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
                if let next = failure.nextStep { Text(next).font(.callout).foregroundStyle(.secondary) }
                HStack {
                    Button("Try Again") { install(state.archive) }
                    Button("Dismiss") { model.runtimeInstalls[release.kind] = nil }
                }
                .controlSize(.small)
            }
        } else {
            HStack(spacing: 8) {
                progress(state.step)
                if state.archive == nil, state.step == nil || isDownloading(state.step) {
                    Button("Cancel") { model.cancelRuntimeInstall(release.kind) }.controlSize(.small)
                }
            }
        }
    }

    private func isDownloading(_ step: RuntimeInstall.Step?) -> Bool {
        if case .downloading = step { true } else { false }
    }

    @ViewBuilder private func progress(_ step: RuntimeInstall.Step?) -> some View {
        switch step {
        case .downloading(let received, let total):
            let fraction = total > 0 ? min(1, Double(received) / Double(total)) : 0
            ProgressView(value: fraction) {
                Text("Downloading \(ByteCountFormatter.string(fromByteCount: received, countStyle: .file)) of \(ByteCountFormatter.string(fromByteCount: total, countStyle: .file))…")
            }
            .accessibilityValue("\(Int(fraction * 100)) percent")
        case .verifying: ProgressView { Text("Checking the checksum…") }
        case .unpacking: ProgressView { Text("Unpacking…") }
        case .checking: ProgressView { Text("Checking that \(release.name) runs…") }
        case nil: ProgressView { Text("Starting…") }
        }
    }

    private func install(_ archive: URL?) {
        model.runtimeInstalls[release.kind] = nil
        model.installRuntime(release.kind, fromArchive: archive) { _ in done() }
    }

    private func chooseArchive() {
        let file: URL
        // UI tests can't drive the open panel; the test build may name the archive instead.
        if Bundle.main.bundleIdentifier?.hasSuffix(".test") == true,
           let path = ProcessInfo.processInfo.environment["SHADOWCODE_TEST_RUNTIME_ARCHIVE"], path.hasPrefix("/") {
            file = URL(fileURLWithPath: path)
        } else {
            let panel = NSOpenPanel()
            panel.canChooseFiles = true
            panel.canChooseDirectories = false
            panel.allowsMultipleSelection = false
            panel.prompt = "Install"
            panel.message = "Choose \(release.fileName) (\(release.name) \(release.version), \(size))."
            guard panel.runModal() == .OK, let url = panel.url else { return }
            file = url
        }
        install(file)
    }
}
