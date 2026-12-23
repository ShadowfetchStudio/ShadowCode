import Foundation
import Testing
@testable import ShadowCodeApp
@testable import ShadowCodeKit

/// What a copy of ShadowCode reaches when it starts: saved keys and the home folder its
/// agents run in. Each choice is a small function of the copy's identifier and its
/// environment. Identifiers and paths are made up, no Keychain call is made, and the only
/// program started is a stand-in that writes down what it was given.
@MainActor @Suite(.serialized) struct StartChoicesTests {
    static let released = "com.shadowfetch.shadowcode"
    static let testBuild = "com.shadowfetch.shadowcode.test"
    static let madeUpTest = "com.example.made-up.test"
    static let madeUp = "com.example.made-up"
    static let library = URL(fileURLWithPath: "/made-up/run/library", isDirectory: true)

    // MARK: SC-084, saved keys

    private func keychainName(_ bundleID: String?, _ environment: [String: String]) -> String? {
        (AppBootstrap.secretStore(bundleID: bundleID, environment: environment) as? Keychain)?.service
    }

    @Test func aTestBuildWithAPrivateLibraryKeepsKeysInMemory() {
        let environment = ["SHADOWCODE_HOME": Self.library.path]
        for bundleID in [Self.testBuild, Self.madeUpTest] {
            #expect(AppBootstrap.secretStore(bundleID: bundleID, environment: environment) is MemorySecretStore,
                    "\(bundleID) with a private library must not write to the login Keychain")
        }
    }

    @Test func everyOtherStartKeepsItsOwnKeychainName() {
        // A test build opened by hand keeps its keys between launches, under its own name.
        #expect(keychainName(Self.madeUpTest, [:]) == Self.madeUpTest)
        #expect(keychainName(Self.madeUpTest, ["HOME": "/made-up/home"]) == Self.madeUpTest)
        // The released app and copies with other names are unchanged.
        #expect(keychainName(Self.released, [:]) == Self.released)
        #expect(keychainName(Self.madeUp, [:]) == Self.madeUp)
        #expect(keychainName(Self.madeUp, ["SHADOWCODE_HOME": Self.library.path]) == Self.madeUp)
        #expect(keychainName(nil, [:]) == "com.shadowfetch.shadowcode.dev")
        #expect(keychainName("", [:]) == "com.shadowfetch.shadowcode.dev")
    }

    // MARK: SC-085, the home folder agents run in

    private func agentHome(_ bundleID: String?, home: String?, account: String? = "/Users/made-up-person") -> String {
        AppBootstrap.agentHome(bundleID: bundleID, environment: home.map { ["HOME": $0] } ?? [:],
                               accountHome: account.map { URL(fileURLWithPath: $0) }, library: AppPaths(root: Self.library)).path
    }

    @Test func aTestBuildNeverRunsAgentsInThePersonsOwnHome() {
        let inLibrary = Self.library.appendingPathComponent("Home").path
        for bundleID in [Self.testBuild, Self.madeUpTest] {
            // Opened by hand: HOME is the person's own, however it is written.
            for home in ["/Users/made-up-person", "/Users/made-up-person/", "/Users/made-up-person/Documents/..", "/users/Made-Up-Person"] {
                #expect(agentHome(bundleID, home: home) == inLibrary, "\(home) is the person's own")
            }
            // No HOME at all would fall back to the person's own; one that isn't a full path says nothing.
            for home in [nil, "", "relative/home", "~"] {
                #expect(agentHome(bundleID, home: home) == inLibrary, "\(home ?? "no HOME") is not a private home")
            }
            // The account's home can't be read: nothing shows that HOME is private.
            #expect(agentHome(bundleID, home: "/made-up/run/home", account: nil) == inLibrary)
        }
    }

    /// `swift run` and the bare program. Nobody ships a copy without an identifier: a fork has its own.
    @Test func aCopyWithoutAnIdentifierDoesNotRunAgentsInThePersonsOwnHome() {
        for bundleID in [nil, ""] {
            for home in ["/Users/made-up-person", nil, "relative/home"] {
                #expect(agentHome(bundleID, home: home) == Self.library.appendingPathComponent("Home").path)
            }
            #expect(agentHome(bundleID, home: "/made-up/run/home") == "/made-up/run/home")
        }
    }

    @Test func aPersonsHomeReachedThroughALinkIsStillTheirs() throws {
        let folder = try appTestScratch.get().appendingPathComponent("home-link-\(UUID().uuidString.prefix(8))")
        let person = folder.appendingPathComponent("person"), link = folder.appendingPathComponent("link")
        try FileManager.default.createDirectory(at: person, withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: person)
        #expect(agentHome(Self.testBuild, home: link.path, account: person.path) == Self.library.appendingPathComponent("Home").path)
        #expect(agentHome(Self.testBuild, home: folder.path, account: person.path) == folder.path)
    }

    @Test func aPrivateHomeGivenToATestBuildIsKept() {
        // What check-start.sh and room-quit.py pass.
        #expect(agentHome(Self.testBuild, home: "/made-up/run/home") == "/made-up/run/home")
        #expect(agentHome(Self.testBuild, home: "/Users/made-up-person/private-home") == "/Users/made-up-person/private-home")
    }

    @Test func theReleasedAppRunsAgentsInThePersonsHomeAsBefore() {
        #expect(agentHome(Self.released, home: "/Users/made-up-person") == "/Users/made-up-person")
        #expect(agentHome(Self.released, home: "/made-up/other-home") == "/made-up/other-home")
        #expect(agentHome(Self.released, home: nil) == NSHomeDirectory())
        #expect(agentHome(Self.madeUp, home: "/Users/made-up-person") == "/Users/made-up-person")
    }

    /// The store the app really opens with, not only the choice. Nothing asks it for a key.
    @Test func everyOtherCopyOpensWithTheKeychainUnderItsOwnName() async throws {
        let folder = try appTestScratch.get().appendingPathComponent("keys-\(UUID().uuidString.prefix(8))")
        let environment = ["HOME": folder.path, "SHADOWCODE_HOME": folder.appendingPathComponent("library").path]
        guard case .success(let model) = AppBootstrap.makeModel(bundleID: Self.madeUp, environment: environment, accountHome: folder) else {
            Issue.record("the copy did not open its library")
            return
        }
        #expect((model.coordinator.secrets as? Keychain)?.service == Self.madeUp)
        await model.coordinator.shutdown()
    }

    /// The whole way from the start of a test build to the agent's program. The person's
    /// home, their `grok` and the library are folders of this test.
    @Test func aTestBuildOpenedByHandStartsGrokWithAPrivateHome() async throws {
        let folder = try appTestScratch.get().appendingPathComponent("by-hand-\(UUID().uuidString.prefix(8))")
        let person = folder.appendingPathComponent("person"), library = folder.appendingPathComponent("library")
        let grok = try StubGrok(in: person.appendingPathComponent(".grok/bin"), record: folder.appendingPathComponent("record"))
        guard case .success(let model) = AppBootstrap.makeModel(bundleID: Self.madeUpTest,
                                                                environment: ["HOME": person.path, "SHADOWCODE_HOME": library.path],
                                                                accountHome: person) else {
            Issue.record("the test build did not open its library")
            return
        }
        let coordinator = model.coordinator
        // SC-084: before anything that could save a key.
        try #require(coordinator.secrets is MemorySecretStore)
        #expect(coordinator.home.path == library.appendingPathComponent("Home").path)
        let attributes = try? FileManager.default.attributesOfItem(atPath: library.appendingPathComponent("Home").path)
        #expect((attributes?[.posixPermissions] as? NSNumber)?.intValue == 0o700)
        // The person's own Grok is not offered. (One in a shared folder such as /opt/homebrew
        // may be: it is found, not started, and it would run without the person's sign-in.)
        #expect(await coordinator.detect(.grok).executable?.path != grok.program.path)
        // Even when the person points at it, it runs without their sign-in.
        _ = await coordinator.checkConnection(kind: .grok, executable: grok.program, modelID: nil, agentID: "made-up")
        let run = try #require(grok.runs.first)
        #expect(run.arguments == "agent stdio")
        #expect(run.home == library.appendingPathComponent("Home").path)
        await coordinator.shutdown()
    }
}

/// A program named `grok` that writes down its arguments, its home folder and the names of
/// the variables it was given, and ends. It is never the real one.
struct StubGrok {
    struct Run { var arguments = "", home = "", findsOpen = false, variables: Set<String> = [] }
    let program: URL
    private let record: URL

    init(in folder: URL, record: URL) throws {
        program = folder.appendingPathComponent("grok")
        self.record = record
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let script = """
        #!/bin/sh
        {
            echo "arguments=$*"
            echo "home=$HOME"
            echo "open=$(command -v open)"
            /usr/bin/env | /usr/bin/sed -n 's/^\\([A-Za-z_][A-Za-z0-9_]*\\)=.*/variable=\\1/p'
        } > '\(record.path).partial'
        /bin/cat '\(record.path).partial' >> '\(record.path)'
        """
        try Data(script.utf8).write(to: program)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: program.path)
    }

    var runs: [Run] {
        var runs: [Run] = []
        for line in ((try? String(contentsOf: record, encoding: .utf8)) ?? "").split(separator: "\n") {
            let parts = line.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false).map(String.init)
            guard parts.count == 2 else { continue }
            if parts[0] == "arguments" { runs.append(Run()) }
            guard !runs.isEmpty else { continue }
            switch parts[0] {
            case "arguments": runs[runs.count - 1].arguments = parts[1]
            case "home": runs[runs.count - 1].home = parts[1]
            case "open": runs[runs.count - 1].findsOpen = parts[1] == "/usr/bin/open"
            default: runs[runs.count - 1].variables.insert(parts[1])
            }
        }
        return runs
    }
}
