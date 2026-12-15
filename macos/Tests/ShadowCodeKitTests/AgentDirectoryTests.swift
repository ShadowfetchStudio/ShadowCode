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

    /// Open-source agents are Supported only after their live Qwen3 4B test. Grok Bot is
    /// connectable because its own connection check is the live round trip (Connected only
    /// when the result file comes back), which needs the owner's routine.
    @Test func onlyAgentsWithAVerifiedRouteAreSupported() {
        let supported = AgentDirectory.entries.filter { $0.support.kind != nil }.map(\.id)
        #expect(supported == ["grok", "grokbot", "openclaw", "hermes", "opencode", "pi", "openinterpreter", "goose", "nanobot"])
        #expect(AgentDirectory.entry("openhands")?.support == .comingSoon)
        #expect(AgentDirectory.entry("nanobot")?.route.contains("approval gate") == true)
        if case .notSupported(let reason) = AgentDirectory.entry("autogpt")?.support { #expect(reason.contains("Docker")) } else { Issue.record("AutoGPT") }
        #expect(AgentDirectory.entry("openinterpreter")?.route.contains("app-server") == true)
        #expect(AgentDirectory.entry(for: .hermes)?.id == "hermes")
        #expect(AgentDirectory.entry("openclaw")?.starsLabel == "396k")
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

        let locator = AgentLocator(home: home, path: "/nonexistent-a:/nonexistent-b", runtimes: runtimes)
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

    @Test func recommendedModelFitsTheBudget() {
        #expect(ModelCatalog.recommended(budget: 16 << 30)?.id == ModelCatalog.qwen3_4b.id)
        // Even on a small Mac the smallest downloadable model is offered (its fit is shown).
        #expect(ModelCatalog.recommended(budget: 1 << 30)?.id == ModelCatalog.qwen3_4b.id)
        #expect(ModelCatalog.recommended()?.downloadable == true)
    }
}
