import ShadowCodeKit
import SwiftUI

extension AppModel {
    /// Reads the saved Local Models settings. The Mac's memory stays as it is, so tests can
    /// stand in for a smaller Mac.
    func loadModelLimits() async {
        modelLimits = ModelLimits(physicalBytes: modelLimits.physicalBytes,
                                  budgetSetting: (try? await coordinator.setting(ModelLimits.budgetKey)) ?? nil,
                                  idleSetting: (try? await coordinator.setting(ModelLimits.idleKey)) ?? nil)
    }
}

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
                    Text("This Mac has \(ByteCountFormatter.string(fromByteCount: model.modelLimits.physicalBytes, countStyle: .memory)) of unified memory. \(model.modelLimits.shortage == .mac ? "The models listed here need a Mac with 16 GB or more." : "Local models may use up to \(ByteCountFormatter.string(fromByteCount: model.modelLimits.budget, countStyle: .memory)), so macOS and your apps keep the rest.")")
                        .foregroundStyle(.hintInk)
                    Text("ShadowCode works only with the models listed here. You can use your own copy of a listed model, but not other model files.")
                        .foregroundStyle(.hintInk)
                    ForEach(ModelCatalog.all) { entry in
                        CatalogRow(entry: entry, installed: model.installedModels.first { $0.id == entry.id }) { consent = entry }
                    }
                }
            }
            .padding(24)
            .frame(maxWidth: 860, alignment: .leading)
        }
        .navigationTitle("Models")
        .task { await model.loadModelLimits() }
        .dropDestination(for: URL.self) { urls, _ in
            let files = urls.filter { $0.pathExtension.lowercased() == "gguf" }
            files.forEach(model.importModelFile)
            return !files.isEmpty
        }
        .sheet(item: $consent) { entry in DownloadConsentSheet(entry: entry) }
    }
}

/// Shown where a download would be when no model ShadowCode offers can be loaded here.
struct ModelShortageText: View {
    let shortage: ModelLimits.Shortage
    let limits: ModelLimits

    var body: some View {
        switch shortage {
        case .mac:
            Text("Agents that use a local model need a Mac with 16 GB of memory or more. This Mac has \(gigabytes(limits.physicalBytes)).")
        case .limit:
            Text("The memory limit for local models is \(gigabytes(limits.budget)), and the smallest model needs more. Raise the limit in Settings › Local Models.")
        }
    }

    private func gigabytes(_ bytes: Int64) -> String { ByteCountFormatter.string(fromByteCount: bytes, countStyle: .memory) }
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
            if case .failed(let reason) = model.modelStatus {
                Text(reason).foregroundStyle(.dangerInk)
                Text("Try again by sending a message. If it keeps failing, check the model file or choose another installed model.").font(.callout).foregroundStyle(.hintInk)
            }
            Text("Agents reach the model through ShadowCode's private gateway on this Mac only (127.0.0.1), each with its own key kept in your Keychain. The model loads when an agent needs it and unloads after \(model.modelLimits.idleMinutes) quiet minutes.")
                .font(.callout).foregroundStyle(.hintInk)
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
    @State private var deleting: ModelDeletion?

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
            if !entry.downloadable && installed == nil {
                Text("Local file only · \(entry.fileName)").font(.callout).textSelection(.enabled)
            }
            Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 4) {
                GridRow { Text(entry.downloadable ? "Download" : "File size").foregroundStyle(.secondary); Text(ByteCountFormatter.string(fromByteCount: entry.sizeBytes, countStyle: .file)) }
                GridRow { Text("Memory while loaded").foregroundStyle(.secondary); Text("about \(ByteCountFormatter.string(fromByteCount: entry.estimatedMemoryBytes, countStyle: .memory)) with \(entry.contextLength / 1024)K context") }
                GridRow { Text("License").foregroundStyle(.secondary); Link(entry.license, destination: entry.licenseURL).foregroundStyle(.linkInk) }
                GridRow { Text("Source").foregroundStyle(.secondary); Link(entry.pageURL.host() ?? "", destination: entry.pageURL).foregroundStyle(.linkInk) }
            }
            .font(.callout)
            progress
            if let installed { BenchmarkRow(model: installed) }
            HStack {
                if let installed {
                    Label("Installed", systemImage: "checkmark.circle.fill").foregroundStyle(.successInk)
                    if model.selectedModelID == installed.id {
                        Text("Default for agents").foregroundStyle(.secondary)
                    } else {
                        Button("Use for Agents") { model.selectModel(installed.id) }
                    }
                    Spacer()
                    Button("Delete…", role: .destructive) {
                        model.perform { deleting = try await model.coordinator.prepareModelDeletion(installed) }
                    }
                } else if model.canCancelDownload(entry) {
                    Spacer()
                    Button("Cancel Download") { model.cancelDownload(entry) }
                } else if case .verifying = model.downloads[entry.id]?.phase {
                    EmptyView()
                } else {
                    if entry.downloadable {
                        Button("Download…", action: requestDownload).buttonStyle(.borderedProminent)
                    }
                    Button("Use a File on This Mac…") { model.importModel(entry) }
                    Spacer()
                }
            }
        }
        .padding(14)
        .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .confirmationDialog("Delete \(deleting?.model.name ?? entry.name)?",
                            isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
                            presenting: deleting) { deletion in
            Button("Delete", role: .destructive) { model.deleteModel(deletion) }
        } message: { deletion in
            if let source = deletion.source {
                Text("ShadowCode stops using the file at \(source.path). The file itself stays where it is. Agents that use this model stop working until a model is installed again.")
            } else if deletion.missing {
                Text("The file is already missing. ShadowCode removes this model from the installed list.")
            } else {
                Text("The \(ByteCountFormatter.string(fromByteCount: deletion.model.sizeBytes, countStyle: .file)) file is removed from this Mac. Agents that use it stop working until a model is installed again.")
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
                Label(reason, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.dangerInk)
            case .cancelled:
                Label("Download cancelled. Nothing was installed.", systemImage: "xmark.circle").foregroundStyle(.hintInk)
            case .installed:
                EmptyView()
            }
        }
    }
}

struct FitLabel: View {
    @Environment(AppModel.self) private var model
    let entry: CatalogModel

    var body: some View {
        let fit = MemoryBudget.fit(entry, budget: model.modelLimits.budget)
        let (text, symbol, color): (String, String, Color) = switch fit {
        case .fits: ("Runs well on this Mac", "checkmark.circle", .successInk)
        case .tight: ("Tight on memory", "exclamationmark.circle", .warningInk)
        case .tooLarge: (model.modelLimits.shortage(for: entry) == .limit ? "Over your memory limit" : "Too large for this Mac", "xmark.circle", .dangerInk)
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
                GridRow { Text("License").foregroundStyle(.secondary); Link(entry.license, destination: entry.licenseURL).foregroundStyle(.linkInk) }
                GridRow { Text("Saved in").foregroundStyle(.secondary); Text(model.coordinator.paths.models.path).font(.caption).textSelection(.enabled).lineLimit(2).truncationMode(.middle) }
            }
            Text("ShadowCode checks the file against its published SHA-256 before use. This model processes prompts on your Mac. Agent tools may contact other services.")
                .font(.callout).foregroundStyle(.hintInk)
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
                    .font(.caption).foregroundStyle(.hintInk).textSelection(.enabled)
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
