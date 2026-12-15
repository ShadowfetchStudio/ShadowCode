import ShadowCodeKit
import SwiftUI

/// Local models: what's installed, what it costs in memory, and downloads that start only
/// after the user agrees to the size and license. There is no cloud fallback.
struct ModelsView: View {
    @Environment(AppModel.self) private var model
    @State private var consent: CatalogModel?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                GatewayStatusPanel()
                VStack(alignment: .leading, spacing: 10) {
                    Text("Resources").font(.title3.weight(.semibold))
                    ResourceMonitorView()
                        .padding(14)
                        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 10))
                }
                .onAppear { model.showResources("models", visible: true) }
                .onDisappear { model.showResources("models", visible: false) }
                VStack(alignment: .leading, spacing: 10) {
                    Text("Models for this Mac").font(.title3.weight(.semibold))
                    Text("This Mac has \(ByteCountFormatter.string(fromByteCount: MemoryBudget.physicalBytes, countStyle: .memory)) of unified memory. Local models may use up to \(ByteCountFormatter.string(fromByteCount: MemoryBudget.defaultBudget(), countStyle: .memory)), so macOS and your apps keep the rest.")
                        .foregroundStyle(.secondary)
                    // Import-only models appear once imported (Finder, drag and drop).
                    ForEach(ModelCatalog.all.filter { entry in entry.downloadable || model.installedModels.contains { $0.id == entry.id } }) { entry in
                        CatalogRow(entry: entry, installed: model.installedModels.first { $0.id == entry.id }) { consent = entry }
                    }
                }
            }
            .padding(24)
            .frame(maxWidth: 860, alignment: .leading)
        }
        .navigationTitle("Models")
        .dropDestination(for: URL.self) { urls, _ in
            let files = urls.filter { $0.pathExtension.lowercased() == "gguf" }
            files.forEach(model.importModelFile)
            return !files.isEmpty
        }
        .sheet(item: $consent) { entry in DownloadConsentSheet(entry: entry) }
    }
}

struct GatewayStatusPanel: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Local model").font(.title3.weight(.semibold))
            HStack(spacing: 10) {
                ModelStatusBadge()
                Spacer()
                if case .ready = model.modelStatus {
                    if let bytes = model.modelFootprint {
                        Text("Using \(ByteCountFormatter.string(fromByteCount: bytes, countStyle: .memory))").monospacedDigit().foregroundStyle(.secondary)
                    }
                    Button("Unload Now") { model.unloadModel() }
                        .help("Give the model's memory back to macOS. It loads again when an agent needs it. Not possible while an agent is using it.")
                } else if case .stopped = model.modelStatus, let id = model.selectedModelID ?? model.installedModels.first?.id {
                    Button("Load Now") { model.loadModel(id) }
                        .help("Load the model now so the next request doesn't wait for it.")
                }
            }
            ModelQueueList(queue: model.modelQueue, compact: false)
            if case .failed(let reason) = model.modelStatus {
                Text(reason).foregroundStyle(.red)
                Text("Try again by sending a message. If it keeps failing, delete the model and download it again.").font(.callout).foregroundStyle(.secondary)
            }
            Text("Agents reach the model through ShadowCode's private gateway on this Mac only (127.0.0.1), each with its own key kept in your Keychain. The model loads when an agent needs it and unloads after 15 quiet minutes.")
                .font(.callout).foregroundStyle(.secondary)
        }
        .padding(14)
        .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

struct CatalogRow: View {
    @Environment(AppModel.self) private var model
    let entry: CatalogModel
    let installed: InstalledModel?
    let requestDownload: () -> Void
    @State private var confirmDelete = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.name).font(.headline)
                    Text(entry.publisher).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                FitLabel(entry: entry)
            }
            Text(entry.summary)
            Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 4) {
                GridRow { Text("Download").foregroundStyle(.secondary); Text(ByteCountFormatter.string(fromByteCount: entry.sizeBytes, countStyle: .file)) }
                GridRow { Text("Memory while loaded").foregroundStyle(.secondary); Text("about \(ByteCountFormatter.string(fromByteCount: entry.estimatedMemoryBytes, countStyle: .memory)) with \(entry.contextLength / 1024)K context") }
                GridRow { Text("License").foregroundStyle(.secondary); Link(entry.license, destination: entry.licenseURL) }
                GridRow { Text("Source").foregroundStyle(.secondary); Link(entry.pageURL.host() ?? "", destination: entry.pageURL) }
            }
            .font(.callout)
            progress
            if let installed { BenchmarkRow(model: installed) }
            HStack {
                if let installed {
                    Label("Installed", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    if model.selectedModelID == installed.id {
                        Text("Default for agents").foregroundStyle(.secondary)
                    } else {
                        Button("Use for Agents") { model.selectModel(installed.id) }
                    }
                    Spacer()
                    Button("Delete…", role: .destructive) { confirmDelete = true }
                } else if case .downloading = model.downloads[entry.id]?.phase {
                    Spacer()
                    Button("Cancel Download") { model.cancelDownload(entry) }
                } else if case .verifying = model.downloads[entry.id]?.phase {
                    EmptyView()
                } else {
                    Button("Download…", action: requestDownload).buttonStyle(.borderedProminent)
                    Button("Use a File on This Mac…") { model.importModel(entry) }
                    Spacer()
                }
            }
        }
        .padding(14)
        .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .confirmationDialog("Delete \(entry.name)?", isPresented: $confirmDelete) {
            Button("Delete", role: .destructive) { if let installed { model.deleteModel(installed) } }
        } message: {
            if let source = model.coordinator.importedModelSource(entry.fileName) {
                Text("ShadowCode stops using the file at \(source.path). The file itself stays where it is. Agents that use this model stop working until a model is installed again.")
            } else {
                Text("The \(ByteCountFormatter.string(fromByteCount: entry.sizeBytes, countStyle: .file)) file is removed from this Mac. Agents that use it stop working until a model is installed again.")
            }
        }
    }

    @ViewBuilder var progress: some View {
        if let progress = model.downloads[entry.id] {
            switch progress.phase {
            case .downloading:
                ProgressView(value: progress.fraction) {
                    Text("Downloading \(ByteCountFormatter.string(fromByteCount: progress.received, countStyle: .file)) of \(ByteCountFormatter.string(fromByteCount: progress.total, countStyle: .file))")
                        .monospacedDigit()
                }
            case .verifying:
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("Checking the file against its published checksum…")
                }
            case .failed(let reason):
                Label(reason, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.red)
            case .cancelled:
                Label("Download cancelled. Nothing was installed.", systemImage: "xmark.circle").foregroundStyle(.secondary)
            case .installed:
                EmptyView()
            }
        }
    }
}

struct FitLabel: View {
    let entry: CatalogModel

    var body: some View {
        let fit = MemoryBudget.fit(entry, budget: MemoryBudget.defaultBudget())
        let (text, symbol, color): (String, String, Color) = switch fit {
        case .fits: ("Runs well on this Mac", "checkmark.circle", .green)
        case .tight: ("Tight on memory", "exclamationmark.circle", .orange)
        case .tooLarge: ("Too large for this Mac", "xmark.circle", .red)
        }
        Label(text, systemImage: symbol).font(.caption).foregroundStyle(color)
    }
}

struct DownloadConsentSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let entry: CatalogModel
    @State private var agreed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Download \(entry.name)?").font(.title2.weight(.semibold))
            Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 6) {
                GridRow { Text("Size").foregroundStyle(.secondary); Text(ByteCountFormatter.string(fromByteCount: entry.sizeBytes, countStyle: .file)) }
                GridRow { Text("From").foregroundStyle(.secondary); Text(entry.downloadURL.host() ?? "").textSelection(.enabled) }
                GridRow { Text("License").foregroundStyle(.secondary); Link(entry.license, destination: entry.licenseURL) }
                GridRow { Text("Saved in").foregroundStyle(.secondary); Text(model.coordinator.paths.models.path).font(.caption).textSelection(.enabled).lineLimit(2).truncationMode(.middle) }
            }
            Text("The file is checked against its published SHA-256 before ShadowCode uses it. Your prompts never leave this Mac; only the download contacts the internet.")
                .font(.callout).foregroundStyle(.secondary)
            Toggle("I accept the \(entry.license) for this model", isOn: $agreed)
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Download") { model.download(entry); dismiss() }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                    .disabled(!agreed)
            }
        }
        .padding(24)
        .frame(width: 480)
    }
}

/// Measured speed for an installed model: run the fixed benchmark through the same queue
/// agents use, and show the latest result with what it ran on.
struct BenchmarkRow: View {
    @Environment(AppModel.self) private var app
    let model: InstalledModel
    @State private var running = false

    var latest: ModelBenchmark? { app.benchmarks.first { $0.modelID == model.id } }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                if let latest {
                    Label {
                        Text(String(format: "%.1f tokens/s writing", latest.generatedTokensPerSecond))
                        + Text(latest.promptTokensPerSecond > 0 ? String(format: " · %.0f tokens/s reading", latest.promptTokensPerSecond) : "")
                        + Text(latest.loadSeconds.map { String(format: " · loaded in %.1f s", $0) } ?? "")
                    } icon: { Image(systemName: "speedometer") }
                    .monospacedDigit()
                } else {
                    Label("Not measured on this Mac yet", systemImage: "speedometer").foregroundStyle(.secondary)
                }
                Spacer()
                if running {
                    ProgressView().controlSize(.small)
                    Text("Measuring…").foregroundStyle(.secondary)
                } else {
                    Button(latest == nil ? "Measure Speed" : "Measure Again") { run() }
                        .help("Runs a fixed 400-token prompt and 128 generated tokens, at temperature 0, through the agents' queue (waits for running requests).")
                }
            }
            if let latest {
                Text("Measured \(latest.at.formatted(date: .abbreviated, time: .shortened)) on \(latest.hardware). \(latest.settings). Timings from \(latest.timingSource).")
                    .font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
            }
        }
        .font(.callout)
    }

    func run() {
        running = true
        Task {
            defer { running = false }
            do { _ = try await app.coordinator.benchmark(model.id) }
            catch { app.error = UserFacingError(error) }
            app.benchmarks = (try? await app.coordinator.benchmarks()) ?? app.benchmarks
        }
    }
}
