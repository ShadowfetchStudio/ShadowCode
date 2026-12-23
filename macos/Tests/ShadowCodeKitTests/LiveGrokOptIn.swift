import Foundation
import Testing
@testable import ShadowCodeKit

/// Decides whether the two live Grok suites may run.
///
/// They start the real `grok` program on a real sign-in, which spends that account's
/// usage. Two things are needed. First the variables that name the program and the home
/// folder whose sign-in it uses (and, for the tools suite, the one that asks for it).
/// Second, when that folder is the home of the person running the tests, a separate
/// variable that says so on purpose. Values left in a shell by an earlier session are
/// then not enough to reach a real account. `TESTING.md` clears all of them before a
/// normal run.
enum LiveGrokOptIn {
    static let program = "SHADOWCODE_LIVE_GROK"
    static let home = "SHADOWCODE_LIVE_GROK_HOME"
    static let tools = "SHADOWCODE_LIVE_GROK_TOOLS"
    /// The separate consent to use the person's own account. Only this exact value counts.
    static let ownAccount = "SHADOWCODE_LIVE_GROK_USE_MY_ACCOUNT"
    static let ownAccountConsent = "yes"

    static func allowed(tools: Bool, environment: [String: String] = ProcessInfo.processInfo.environment,
                        accountHome: URL? = LiveGrokOptIn.accountHome) -> Bool {
        func isSet(_ name: String) -> Bool { environment[name]?.isEmpty == false }
        guard isSet(program), isSet(home), !tools || isSet(Self.tools) else { return false }
        return environment[ownAccount] == ownAccountConsent
            || !isAccount(URL(fileURLWithPath: environment[home]!), accountHome: accountHome)
    }

    /// The home folder of the account that runs the tests, from the user record. `HOME` and
    /// `CFFIXED_USER_HOME` point at a private folder in a run set up as TESTING.md says, so
    /// they cannot answer this.
    static let accountHome: URL? = {
        guard let folder = getpwuid(getuid())?.pointee.pw_dir else { return nil }
        return URL(fileURLWithPath: String(cString: folder), isDirectory: true)
    }()

    /// True when `given` is the account's home folder, however the path is spelled, or when
    /// the Grok folder inside it (where the CLI keeps its sign-in) is the account's own.
    /// An account home that cannot be read counts as a match: the consent is asked for.
    static func isAccount(_ given: URL, accountHome: URL?) -> Bool {
        guard let accountHome else { return true }
        return sameFile(given, accountHome)
            || sameFile(given.appendingPathComponent(".grok"), accountHome.appendingPathComponent(".grok"))
    }

    /// The same file or folder on disk (links followed); paths are compared when either is missing.
    static func sameFile(_ first: URL, _ second: URL) -> Bool {
        var one = stat(), other = stat()
        if stat(first.path, &one) == 0, stat(second.path, &other) == 0 {
            return one.st_dev == other.st_dev && one.st_ino == other.st_ino
        }
        return first.standardizedFileURL.path == second.standardizedFileURL.path
    }
}

@Suite struct LiveGrokOptInTests {
    /// Two folders: one stands for the home of the account, the other for a private home.
    private func homes() throws -> (account: URL, other: URL) {
        let base = temporaryDirectory("live-grok-homes")
        let account = base.appendingPathComponent("account"), other = base.appendingPathComponent("private")
        for folder in [account, other] { try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true) }
        return (account, other)
    }

    /// What a shell holds when both suites were asked for. The program is never started here.
    private func asked(home: String, _ more: [String: String] = [:]) -> [String: String] {
        ["SHADOWCODE_LIVE_GROK": "/fixture/bin/grok", "SHADOWCODE_LIVE_GROK_HOME": home, "SHADOWCODE_LIVE_GROK_TOOLS": "1"]
            .merging(more) { $1 }
    }

    @Test func nothingRunsUntilTheProgramAndTheHomeAreNamed() throws {
        let (account, other) = try homes()
        #expect(!LiveGrokOptIn.allowed(tools: false, environment: [:], accountHome: account))
        #expect(!LiveGrokOptIn.allowed(tools: false, environment: ["SHADOWCODE_LIVE_GROK": "/fixture/bin/grok"], accountHome: account))
        #expect(!LiveGrokOptIn.allowed(tools: false, environment: ["SHADOWCODE_LIVE_GROK_HOME": other.path], accountHome: account))
        #expect(!LiveGrokOptIn.allowed(tools: false, environment: asked(home: other.path, ["SHADOWCODE_LIVE_GROK": ""]), accountHome: account))
        // The tools suite also needs its own variable.
        var withoutTools = asked(home: other.path)
        withoutTools["SHADOWCODE_LIVE_GROK_TOOLS"] = nil
        #expect(LiveGrokOptIn.allowed(tools: false, environment: withoutTools, accountHome: account))
        #expect(!LiveGrokOptIn.allowed(tools: true, environment: withoutTools, accountHome: account))
    }

    /// As before: a home made for the run needs nothing more.
    @Test func aPrivateHomeNeedsNoSecondConsent() throws {
        let (account, other) = try homes()
        #expect(LiveGrokOptIn.allowed(tools: false, environment: asked(home: other.path), accountHome: account))
        #expect(LiveGrokOptIn.allowed(tools: true, environment: asked(home: other.path), accountHome: account))
    }

    @Test func theAccountsOwnHomeNeedsTheSecondConsent() throws {
        let (account, other) = try homes()
        let link = other.appendingPathComponent("link-to-account")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: account)
        // The same folder, spelled four ways.
        for spelling in [account.path, account.path + "/", other.path + "/../account", link.path] {
            for tools in [false, true] {
                #expect(!LiveGrokOptIn.allowed(tools: tools, environment: asked(home: spelling), accountHome: account),
                        "\(spelling) is the account's home and ran without the second consent")
                for wrong in ["", "1", "true", "YES", " yes"] {
                    let environment = asked(home: spelling, ["SHADOWCODE_LIVE_GROK_USE_MY_ACCOUNT": wrong])
                    #expect(!LiveGrokOptIn.allowed(tools: tools, environment: environment, accountHome: account))
                }
                let consented = asked(home: spelling, ["SHADOWCODE_LIVE_GROK_USE_MY_ACCOUNT": "yes"])
                #expect(LiveGrokOptIn.allowed(tools: tools, environment: consented, accountHome: account))
            }
        }
        // The consent alone starts nothing.
        #expect(!LiveGrokOptIn.allowed(tools: false, environment: ["SHADOWCODE_LIVE_GROK_USE_MY_ACCOUNT": "yes"], accountHome: account))
    }

    /// A private home whose `.grok` is a link to the account's own is still that account.
    @Test func aHomeThatBorrowsTheAccountsGrokFolderNeedsItToo() throws {
        let (account, other) = try homes()
        try FileManager.default.createDirectory(at: account.appendingPathComponent(".grok"), withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(at: other.appendingPathComponent(".grok"),
                                                   withDestinationURL: account.appendingPathComponent(".grok"))
        #expect(!LiveGrokOptIn.allowed(tools: false, environment: asked(home: other.path), accountHome: account))
        let consented = asked(home: other.path, ["SHADOWCODE_LIVE_GROK_USE_MY_ACCOUNT": "yes"])
        #expect(LiveGrokOptIn.allowed(tools: false, environment: consented, accountHome: account))
    }

    @Test func anAccountHomeThatCannotBeReadCountsAsTheAccounts() throws {
        let (_, other) = try homes()
        #expect(!LiveGrokOptIn.allowed(tools: false, environment: asked(home: other.path), accountHome: nil))
    }

    /// `HOME` is a private folder in an isolated run; the account's home is still found.
    @Test func theAccountsHomeIsReadFromTheUserRecord() throws {
        let account = try #require(LiveGrokOptIn.accountHome)
        #expect(account.path.hasPrefix("/") && account.path != "/")
        // A run set up as TESTING.md says keeps HOME and TMPDIR side by side in its own folder.
        let environment = ProcessInfo.processInfo.environment
        func parent(_ path: String) -> String { URL(fileURLWithPath: path).deletingLastPathComponent().standardizedFileURL.path }
        if let home = environment["HOME"], let temporary = environment["TMPDIR"], parent(home) == parent(temporary) {
            #expect(!LiveGrokOptIn.sameFile(account, URL(fileURLWithPath: home)), "the run's private home was taken for the account's home")
        }
    }

    /// The lines of TESTING.md's "Isolate one run" block that prepare the environment:
    /// everything before the block starts recording the revision.
    private func documentedSetup() throws -> String {
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("TESTING.md")
        let text = try String(contentsOf: file, encoding: .utf8)
        let section = try #require(text.components(separatedBy: "\n## Isolate one run\n").dropFirst().first)
        let block = try #require(section.components(separatedBy: "```bash\n").dropFirst().first?.components(separatedBy: "\n```").first)
        let setup = block.split(separator: "\n").prefix { !$0.hasPrefix("git ") }.joined(separator: "\n")
        try #require(setup.contains("export HOME=") && setup.contains("unset SHADOWCODE_TEST_LOGIN_KEYCHAIN"),
                     "TESTING.md's setup block was not found where this test reads it")
        return setup
    }

    /// The proof for SC-087: a shell that still holds every opt-in, pointing at a stand-in
    /// `grok`, runs the documented setup. Nothing that could start a live suite is left.
    @Test(arguments: ["/bin/bash", "/bin/zsh"])
    func theDocumentedSetupClearsEveryLiveOptIn(shell: String) async throws {
        let base = temporaryDirectory("documented-setup")
        try FileManager.default.createDirectory(at: base.appendingPathComponent("macos"), withIntermediateDirectories: true)
        let grok = base.appendingPathComponent("grok")
        try Data("#!/bin/sh\necho run > \"$0-was-run\"\n".utf8).write(to: grok)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: grok.path)
        let before = [
            "PATH": "/usr/bin:/bin", "HOME": base.path, "SHADOWCODE_QA_ROOT": base.path,
            "SHADOWCODE_LIVE_GROK": grok.path, "SHADOWCODE_LIVE_GROK_HOME": base.path, "SHADOWCODE_LIVE_GROK_TOOLS": "1",
            "SHADOWCODE_LIVE_GROK_USE_MY_ACCOUNT": "yes", "SHADOWCODE_LIVE_DATA": base.path, "SHADOWCODE_LIVE_other_2": "x",
            "SHADOWCODE_TEST_LOGIN_KEYCHAIN": "1", "SHADOWCODE_ROOM_PROBE": "1",
        ]
        // Before: the account's own home with every opt-in set would run both suites.
        #expect(LiveGrokOptIn.allowed(tools: true, environment: before, accountHome: base))

        let script = "cd \"$SHADOWCODE_QA_ROOT\"\n" + (try documentedSetup()) + "\nenv\n"
        let printed = try #require(await ExecutableSearch.output(URL(fileURLWithPath: shell), ["-c", script], environment: before),
                                   "the documented setup did not run to its end in \(shell)")
        var after: [String: String] = [:]
        for line in printed.split(separator: "\n") {
            guard let cut = line.firstIndex(of: "=") else { continue }
            after[String(line[..<cut])] = String(line[line.index(after: cut)...])
        }
        // The block ran: the home is the run's own folder now.
        #expect(after["HOME"]?.hasPrefix(base.path + "/shadowcode-check.") == true)
        let left = after.keys.filter { $0.hasPrefix("SHADOWCODE_LIVE_") || $0 == "SHADOWCODE_TEST_LOGIN_KEYCHAIN" || $0 == "SHADOWCODE_ROOM_PROBE" }
        #expect(left.isEmpty, "the documented setup leaves \(left.sorted()) set")
        #expect(!LiveGrokOptIn.allowed(tools: false, environment: after, accountHome: base))
        #expect(!LiveGrokOptIn.allowed(tools: true, environment: after, accountHome: base))
        #expect(!FileManager.default.fileExists(atPath: grok.path + "-was-run"))
    }

    /// Both suites ask this gate and nothing else, so one of them cannot drift back to
    /// reading the variables itself.
    @Test func bothLiveGrokSuitesAskThisGate() throws {
        let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        for (file, call) in [("LiveGrokTests.swift", "LiveGrokOptIn.allowed(tools: false)"),
                             ("LiveGrokToolsTests.swift", "LiveGrokOptIn.allowed(tools: true)")] {
            let source = try String(contentsOf: folder.appendingPathComponent(file), encoding: .utf8)
            let suite = try #require(source.split(separator: "\n").first { $0.hasPrefix("@Suite(") })
            #expect(suite.contains(".enabled(if: \(call))"), "\(file) decides for itself when it runs")
        }
    }
}
