import Foundation
import Testing
@testable import ShadowCodeKit

@Suite struct AgentDirectoryTests {
    @Test func subscriptionsComeFirstThenOpenSourceByStars() {
        #expect(AgentDirectory.subscriptions.map(\.id) == ["grok", "grokbot"])
        let open = AgentDirectory.openSource
        #expect(open.map(\.id) == ["openclaw", "hermes", "opencode", "autogpt", "pi", "openhands", "openinterpreter", "goose", "nanobot"])
        let ranks: [Int] = open.compactMap(\.rank)
        #expect(ranks == Array(1...open.count))
        let stars: [Int] = open.compactMap(\.stars)
        #expect(stars == stars.sorted(by: >), "ranks must follow the star counts")
        for entry in open {
            #expect(entry.repository?.host == "github.com", "\(entry.id) needs its repository")
            #expect(!entry.licence.isEmpty)
        }
        #expect(Set(AgentDirectory.entries.map(\.id)).count == AgentDirectory.entries.count)
    }

    /// The live end-to-end test each Supported entry passed with the real agent (KNOWN_ISSUES
    /// and TEST_HISTORY record the runs). An entry may say Supported only if it is listed
    /// here and its live test file is in this target; Grok Bot has no live run (its round
    /// trip needs the owner's routine), so it is a Preview.
    static let liveTests: [String: String] = [
        "grok": "LiveGrokToolsTests", "openclaw": "LiveOpenClawTests", "hermes": "LiveHermesTests",
        "opencode": "LiveOpenCodeTests", "pi": "LivePiTests", "openinterpreter": "LiveOpenInterpreterTests",
        "goose": "LiveGooseTests", "nanobot": "LiveNanobotTests",
    ]

    @Test func onlyAgentsWithAVerifiedRouteAreSupported() {
        let connectable = AgentDirectory.entries.filter { $0.support.kind != nil }.map(\.id)
        #expect(connectable == ["grok", "grokbot", "openclaw", "hermes", "opencode", "pi", "openinterpreter", "goose", "nanobot"])
        let supported = AgentDirectory.entries.filter { if case .supported = $0.support { true } else { false } }.map(\.id)
        #expect(Set(supported) == Set(Self.liveTests.keys), "Supported needs a passed live test with the real agent")
        let here = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        for (id, suite) in Self.liveTests {
            #expect(FileManager.default.fileExists(atPath: here.appendingPathComponent("\(suite).swift").path), "\(id): \(suite) is missing")
        }
        #expect(AgentDirectory.entry("grokbot")?.support == .preview(.grokBot), "Grok Bot is tested only against a stand-in")
        #expect(AgentDirectory.entry("grokbot")?.support.label == "Preview")
        #expect(AgentDirectory.entry("openhands")?.support == .comingSoon)
        #expect(AgentDirectory.entry("nanobot")?.route.contains("approval gate") == true)
        if case .notSupported(let reason) = AgentDirectory.entry("autogpt")?.support { #expect(reason.contains("Docker")) } else { Issue.record("AutoGPT") }
        #expect(AgentDirectory.entry("openinterpreter")?.route.contains("app-server") == true)
        #expect(AgentDirectory.entry(for: .hermes)?.id == "hermes")
        #expect(AgentDirectory.entry("openclaw")?.starsLabel == "396k")
    }

    /// A Preview can be chosen and set up like a Supported entry, but never reads "Supported".
    @Test func previewEntriesAreConnectableAndSayPreview() {
        let preview = DirectoryEntry.Support.preview(.grokBot)
        #expect(preview.kind == .grokBot, "selectable: it names the adapter to connect")
        #expect(preview.label == "Preview")
        #expect(preview != .supported(.grokBot))
        #expect(AgentDirectory.entry(for: .grokBot)?.id == "grokbot")
        #expect(DirectoryEntry.previewNote.contains("stand-in"))
        #expect(DirectoryEntry.Support.supported(.hermes).label == "Supported")
    }

    @Test func locatorFindsExecutablesWithoutRunningThem() throws {
        let home = temporaryDirectory()
        let manager = FileManager.default
        // goose in ~/.local/bin (executable), opencode in its own installer folder, pi present
        // but not executable, nanobot a directory: only the first two count.
        for (folder, name, mode) in [(".local/bin", "goose", 0o755), (".opencode/bin", "opencode", 0o755), (".local/bin", "pi", 0o644)] {
            let dir = home.appendingPathComponent(folder)
            try manager.createDirectory(at: dir, withIntermediateDirectories: true)
            let file = dir.appendingPathComponent(name)
            try "#!/bin/sh\necho should-not-run > \(home.path)/ran\n".write(to: file, atomically: true, encoding: .utf8)
            try manager.setAttributes([.posixPermissions: mode], ofItemAtPath: file.path)
        }
        try manager.createDirectory(at: home.appendingPathComponent(".local/bin/nanobot"), withIntermediateDirectories: true)
        let runtimes = home.appendingPathComponent("Runtimes")
        try manager.createDirectory(at: runtimes.appendingPathComponent("openhands/bin"), withIntermediateDirectories: true)
        let managed = runtimes.appendingPathComponent("openhands/bin/openhands")
        try "#!/bin/sh\n".write(to: managed, atomically: true, encoding: .utf8)
        try manager.setAttributes([.posixPermissions: 0o755], ofItemAtPath: managed.path)

        let locator = AgentLocator(home: home, path: "/nonexistent-a:/nonexistent-b", runtimes: runtimes, sharedFolders: [])
        let found = locator.locateAll(AgentDirectory.openSource.filter { ["goose", "opencode", "pi", "nanobot", "openhands"].contains($0.id) })
        #expect(found["goose"]?.lastPathComponent == "goose")
        #expect(found["opencode"]?.path.hasSuffix(".opencode/bin/opencode") == true)
        #expect(found["pi"] == nil && found["nanobot"] == nil)
        #expect(found["openhands"]?.path == managed.path, "ShadowCode's own runtimes folder is searched first")
        #expect(!manager.fileExists(atPath: home.appendingPathComponent("ran").path), "nothing was run")
        let folders = locator.folders(for: AgentDirectory.entry("opencode")!)
        #expect(folders.first == runtimes.appendingPathComponent("opencode/bin").path)
        #expect(Set(folders).count == folders.count)
    }

    /// Only a model this Mac can load is recommended. A tight fit still counts: it is the only
    /// model a 16 GB Mac has.
    @Test func recommendedModelFitsTheMac() {
        #expect(ModelCatalog.recommended(budget: 16 << 30)?.id == ModelCatalog.qwen3_4b.id)
        #expect(ModelCatalog.recommended(budget: 1 << 30) == nil, "a model that can't be loaded isn't recommended")
        let small = ModelLimits(physicalBytes: 8 << 30)
        #expect(small.recommendedModel == nil)
        #expect(small.shortage(for: ModelCatalog.qwen3_4b) == .mac)
        for gigabytes: Int64 in [16, 18, 24, 32] {
            let limits = ModelLimits(physicalBytes: gigabytes << 30)
            #expect(limits.recommendedModel?.id == ModelCatalog.qwen3_4b.id, "\(gigabytes) GB")
            #expect(limits.shortage(for: ModelCatalog.qwen3_4b) == nil)
        }
        #expect(MemoryBudget.fit(ModelCatalog.qwen3_4b, budget: ModelLimits(physicalBytes: 16 << 30).budget) == .tight)
        #expect(!ModelCatalog.qwen3_4b.summary.contains("any Apple silicon Mac"))
    }

    @Test func savedLimitsAreReadAndUnusableOnesLeaveTheDefault() {
        let saved = ModelLimits(physicalBytes: 24 << 30, budgetSetting: "4.0", idleSetting: "60")
        #expect(saved.budget == 4 << 30)
        #expect(saved.idleMinutes == 60)
        #expect(saved.shortage(for: ModelCatalog.qwen3_4b) == .limit, "raising the limit would help")
        for invalid in ["nan", "inf", "1e300", "-1", ""] {
            let limits = ModelLimits(physicalBytes: 24 << 30, budgetSetting: invalid, idleSetting: invalid)
            #expect(limits == ModelLimits(physicalBytes: 24 << 30), "\(invalid)")
        }
    }

    /// "Raise the limit" is advice only where the limit can go high enough.
    @Test func aModelOverTheBudgetGetsAdviceThatCanWork() async throws {
        for (gigabytes, works) in [(Int64(8), false), (24, true)] {
            let advice = MemoryBudget.advice(for: ModelCatalog.qwen3_4b, physical: gigabytes << 30)
            #expect(advice.contains("Raise the memory limit") == works, "\(gigabytes) GB: \(advice)")
            #expect(!advice.isEmpty)
        }
    }

    // MARK: Consent wording (SC-008)

    /// How each agent's commands reach the person when they are allowed, from its adapter.
    /// A sentence may promise a request for each command only for the agents in `asksEach`.
    static let asksEach: Set<AgentKind> = [.opencode, .pi, .nanobot, .openclaw, .goose, .muse, .dot]

    @Test func everyAgentsConsentTextMatchesHowItBehaves() {
        let promise = "Asks you before it changes a file, runs a command or uses the network. You decide each request."
        for kind in AgentKind.allCases {
            let allowed = Autonomy.supervised.explanation(for: kind, commandsAllowed: true)
            #expect((allowed == promise) == Self.asksEach.contains(kind), "\(kind): \(allowed)")
        }
        #expect(Autonomy.supervised.explanation(for: .hermes, commandsAllowed: false) == promise, "without commands Hermes asks for everything it can do")
        #expect(AgentKind.hermes.commandRule == "Hermes asks before commands it considers dangerous. It runs other commands without asking, and a command can change files or use the network.")
        for kind in [AgentKind.opencode, .pi, .nanobot, .openclaw] {
            #expect(kind.commandRule.hasSuffix("asks before each command."))
        }
        for kind in [AgentKind.goose, .grok, .grokBot] {
            #expect(kind.commandRule.contains("This setting doesn't change"), "\(kind) doesn't read the setting")
        }
        #expect(AgentKind.openinterpreter.commandRule.contains("sandbox"))
        for kind in AgentKind.allCases {
            #expect(Autonomy.readOnly.explanation(for: kind, commandsAllowed: true) == Autonomy.readOnly.explanation(for: kind, commandsAllowed: false))
        }
    }

    // MARK: Directions people can follow (SC-038)

    /// Every "Settings › Page" in the app's own words names a page Settings has.
    @Test func settingsDirectionsNameRealPages() throws {
        let sources = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources")
        let settings = try String(contentsOf: sources.appendingPathComponent("ShadowCodeApp/Views/SettingsView.swift"), encoding: .utf8)
        let pages = settings.matches(of: /Tab\("([^"]+)"/).map { String($0.1) }
        #expect(pages.count == 7)
        let files = try #require(FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil))
        var checked = 0
        for case let file as URL in files where file.pathExtension == "swift" {
            for line in try String(contentsOf: file, encoding: .utf8).split(separator: "\n") {
                // Another product's settings, or a comment.
                if line.contains("T3 Code") || line.contains("Grok Bot") || line.contains("System Settings") || line.trimmingCharacters(in: .whitespaces).hasPrefix("//") { continue }
                for reference in String(line).components(separatedBy: "Settings › ").dropFirst() {
                    checked += 1
                    #expect(pages.contains { reference.hasPrefix($0) }, "\(file.lastPathComponent): \(line)")
                }
                #expect(!line.contains("in Settings,") && !line.contains("in Settings.") && !line.contains("another port in"), "\(file.lastPathComponent): \(line)")
            }
        }
        #expect(checked > 5)
    }

    @Test func aMissingProgramSendsPeopleToCheckAgain() throws {
        do {
            _ = try ManagedProcess(spec: LaunchSpec(executable: URL(fileURLWithPath: "/nonexistent/agent"), workingDirectory: temporaryDirectory()))
            Issue.record("started a program that isn't there")
        } catch let error as ShadowError {
            #expect(error.nextStep?.contains("Check Again") == true, "\(error.nextStep ?? "no next step")")
        }
    }

    private func gateway(port: UInt16) throws -> InferenceGateway {
        let folder = temporaryDirectory()
        var configuration = InferenceGateway.Configuration()
        configuration.port = port
        return InferenceGateway(provider: LlamaServerProvider(binary: nil, logDirectory: folder),
                                store: try Store(url: folder.appendingPathComponent("test.sqlite")),
                                secrets: MemorySecretStore(), modelsDirectory: folder, configuration: configuration)
    }

    @Test(.timeLimit(.minutes(1)))
    func unansweredGatewayBindTimesOutAndAllowsRestart() async throws {
        let service = try gateway(port: 0)
        do {
            _ = try await service.start(timeout: .milliseconds(50)) { _, _ in }
            Issue.record("An unbound gateway published a port")
        } catch let error as ShadowError {
            #expect(error.nextStep?.contains("Quit and reopen ShadowCode") == true)
        }
        #expect(await service.baseURL == nil)
        let address = try await service.start()
        #expect(address.host == "127.0.0.1" && (address.port ?? 0) > 0)
        await service.stop()
        #expect(await service.baseURL == nil)
    }

    @Test func aBusyGatewayPortSaysWhatToDo() async throws {
        let first = try gateway(port: 0)
        let port = try #require(try await first.start().port)
        let second = try gateway(port: UInt16(port))
        do {
            _ = try await second.start()
            Issue.record("two gateways share a port")
        } catch let error as ShadowError {
            #expect(error.nextStep?.contains("Quit and reopen ShadowCode") == true, "\(error)")
        }
        await second.stop()
        await first.stop()
    }
}
