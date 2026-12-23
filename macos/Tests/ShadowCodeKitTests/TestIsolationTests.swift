import Foundation
import Testing

/// Tests run on people's own Macs, where a private home folder moves neither the settings
/// nor the Keychain (review finding SC-097). This reads the test files and fails when one of
/// them reaches what the installed app uses: the standard data folder, the Keychain or the
/// shared settings. A test that must name one of them is listed in `allowed` with the reason.
@Suite struct TestIsolationTests {
    enum Reach: CaseIterable {
        case folder, keychain, settings

        /// What a line of a test must not contain.
        var pattern: String {
            switch self {
            case .folder:
                #"\bAppPaths\.standard\b|\bpaths:\s*(try[?!]?\s+)?\.standard\b|\bAppBootstrap\.makeModel\b|"#
                    + Self.typeFirst("AppPaths", #"standard\b"#)
            case .keychain: #"\bKeychain(\.init)?\(|"# + Self.typeFirst("Keychain", #"init\("#)
            // `open` makes an app model on the shared settings.
            case .settings:
                #"\bUserDefaults(\.standard\b|(\.init)?\(\))|\bAppBootstrap\.open\b|"#
                    + Self.typeFirst("UserDefaults", #"(standard\b|init\(\))"#)
            }
        }

        /// The type written first: `let paths: AppPaths = .standard()`, `-> AppPaths { .standard() }`.
        private static func typeFirst(_ type: String, _ member: String) -> String {
            #"(:|->)\s*"# + type + #"[?!]?\s*[={]\s*(return\s+)?(try[?!]?\s+)?\."# + member
        }

        var instead: String {
            switch self {
            case .folder: "use AppPaths(root:) with a temporary folder"
            case .keychain: "use MemorySecretStore"
            case .settings: "give the AppModel a MemorySettings, and use no UserDefaults.standard"
            }
        }
    }

    static let allowed: [(file: String, reach: Reach, reason: String)] = [
        ("FoundationTests.swift", .keychain,
         "tests the Keychain store itself: under a made-up name, only on the disposable CI Mac (SHADOWCODE_TEST_LOGIN_KEYCHAIN), and that a bad account name is refused before any Keychain call"),
        ("CompanionTests.swift", .settings,
         "the Quick Chat shortcut is kept in the standard settings only; the test saves the value and puts it back"),
        ("SystemPresenceTests.swift", .settings,
         "the Quick Chat shortcut again: an unlikely one is stored for the length of the test, so that a failure can't take the person's own, and the saved value is put back"),
        ("StartupFailureTests.swift", .settings,
         "tests AppBootstrap.open itself, with a temporary folder and a secret store in memory; an app model it makes only reads the shared settings, and no test here changes a choice of that model"),
        ("StartupFailureTests.swift", .folder,
         "checks that a library folder that is not a full path is refused; nothing is opened"),
        ("AppPathsTests.swift", .folder,
         "tests the rule for the standard folder itself; it looks only at the answer and creates nothing"),
        ("StartChoicesTests.swift", .folder,
         "tests AppBootstrap.makeModel itself, with made-up identifiers and a temporary folder for the home and the library"),
    ]

    /// The lines of one test file that reach something shared.
    static func problems(in text: String) throws -> [(line: Int, reach: Reach)] {
        // Comments may name these things.
        let lines = text.components(separatedBy: "\n").map { $0.trimmingCharacters(in: .whitespaces).hasPrefix("//") ? "" : $0 }
        let code = lines.joined(separator: "\n")
        func matches(_ pattern: String) throws -> [Range<String.Index>] {
            try NSRegularExpression(pattern: pattern).matches(in: code, range: NSRange(code.startIndex..., in: code))
                .compactMap { Range($0.range, in: code) }
        }
        var found = try Reach.allCases.flatMap { reach in try matches(reach.pattern).map { ($0.lowerBound, reach) } }
        // Without a store of its own an app model remembers its choices in the shared settings.
        for call in try matches(#"\bAppModel(\.init)?\(|\.init\(\s*coordinator:"#) where !arguments(code[call.lowerBound...]).contains("settings:") {
            found.append((call.lowerBound, .settings))
        }
        return found.map { place, reach in (code[..<place].count { $0 == "\n" } + 1, reach) }
    }

    /// The text from the first opening bracket to the one that closes it.
    private static func arguments(_ text: Substring) -> Substring {
        var depth = 0
        for index in text.indices {
            if text[index] == "(" { depth += 1 }
            if text[index] == ")" { depth -= 1; if depth == 0 { return text[...index] } }
        }
        return text
    }

    @Test func noTestReachesWhatTheInstalledAppUses() throws {
        let tests = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        var checked = 0
        for path in try FileManager.default.subpathsOfDirectory(atPath: tests.path).sorted()
        // This file's own examples would count.
        where path.hasSuffix(".swift") && !path.hasSuffix("/TestIsolationTests.swift") {
            checked += 1
            let file = URL(fileURLWithPath: path).lastPathComponent
            for (line, reach) in try Self.problems(in: try String(contentsOf: tests.appendingPathComponent(path), encoding: .utf8))
            where !Self.allowed.contains(where: { $0.file == file && $0.reach == reach }) {
                Issue.record("\(path):\(line) reaches what the installed app uses: \(reach.instead)")
            }
        }
        #expect(checked > 90, "only \(checked) test files were found")
    }

    @Test(arguments: [
        ("let c = try Coordinator(paths: AppPaths.standard(), secrets: MemorySecretStore())", Reach.folder),
        ("let c = try Coordinator(paths: .standard(), secrets: MemorySecretStore())", .folder),
        ("let c = try Coordinator(paths: try .standard(), secrets: MemorySecretStore())", .folder),
        ("let c = Coordinator(paths: try! .standard(), secrets: MemorySecretStore())", .folder),
        ("let paths = AppPaths.standard(bundleID: nil, environment: [:])", .folder),
        ("let result = AppBootstrap.makeModel()", .folder),
        ("let paths: AppPaths = .standard()", .folder),
        ("let paths: AppPaths = try .standard()", .folder),
        ("let paths: AppPaths? = try? .standard()", .folder),
        ("var paths: AppPaths { .standard() }", .folder),
        ("func paths() throws -> AppPaths { try .standard() }", .folder),
        (#"let c = try Coordinator(paths: paths, secrets: Keychain(service: "made-up"))"#, .keychain),
        (#"let store = Keychain.init(service: "made-up")"#, .keychain),
        (#"let store: Keychain = .init(service: "made-up")"#, .keychain),
        ("let model = AppModel(coordinator: c)", .settings),
        ("let model = AppModel(coordinator: try Coordinator(paths: paths,\n    secrets: MemorySecretStore()))", .settings),
        ("let model: AppModel = .init(coordinator: c)", .settings),
        ("let model = AppModel(\n    coordinator: c)\nlet other = AppModel(coordinator: c, settings: MemorySettings())", .settings),
        ("UserDefaults.standard.set(true, forKey: \"inspector.visible\")", .settings),
        ("let model = AppModel(coordinator: c, settings: UserDefaults.standard)", .settings),
        ("let defaults: UserDefaults = .standard", .settings),
        ("let defaults: UserDefaults = .init()", .settings),
        ("var defaults: UserDefaults { .standard }", .settings),
        ("let result = AppBootstrap.open(paths: paths, secrets: MemorySecretStore(), home: folder)", .settings),
    ])
    func eachWayToReachThemIsFound(text: String, reach: Reach) throws {
        let found = try Self.problems(in: "\n" + text)
        #expect(found.map(\.reach) == [reach] && found.first?.line == 2, "\(text)")
    }

    @Test(arguments: [
        "let c = try Coordinator(paths: AppPaths(root: folder), secrets: MemorySecretStore())",
        "let model = AppModel(coordinator: c, settings: MemorySettings())",
        "let model = AppModel(\n    coordinator: try Coordinator(paths: paths, secrets: MemorySecretStore()),\n    settings: settings)",
        "    // AppPaths.standard() and Keychain(service:) belong to the app.",
        "@Suite struct KeychainTests {}",
        "func makeModel() -> AppModel { model }",
        "let paths: AppPaths = .init(root: folder)",
        #"let defaults: UserDefaults = .init(suiteName: "made-up")!"#,
        "#expect(QuickChatSettings.shortcut == .standard)",
    ])
    func whatTestsMayDoIsNotReported(text: String) throws {
        #expect(try Self.problems(in: text).isEmpty, "\(text)")
    }
}
