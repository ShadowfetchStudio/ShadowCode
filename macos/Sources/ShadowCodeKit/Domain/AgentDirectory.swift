import Foundation

/// The agents ShadowCode offers in onboarding and Settings › Agents: the person's
/// subscriptions on top, then open-source agents ranked by GitHub stars (owner request,
/// 2026-12-15, ONBOARDING_SPEC). The directory is data, not a promise: an entry says
/// "Supported" only when ShadowCode has an adapter that passed a live test with the real
/// agent (reply, approved edit, denied edit, cancel); "Preview" when the adapter exists but
/// has been tested only against a stand-in; otherwise "Coming soon" or "Not supported" with
/// the reason.
public struct DirectoryEntry: Sendable, Equatable, Identifiable {
    public enum Group: String, Sendable { case subscription, openSource }

    public enum Support: Sendable, Equatable {
        /// An adapter exists and passed the live test; `kind` is what ShadowCode connects.
        case supported(AgentKind)
        /// An adapter exists and passed its tests against a stand-in, but its live round trip
        /// with the real agent hasn't run. It stays selectable and can be set up; it is never
        /// called Supported until that live run passes.
        case preview(AgentKind)
        /// No adapter yet. Shown, never selectable as connected.
        case comingSoon
        /// No clean local route; the reason is shown.
        case notSupported(String)

        public var kind: AgentKind? {
            switch self {
            case .supported(let kind), .preview(let kind): kind
            case .comingSoon, .notSupported: nil
            }
        }
        public var label: String {
            switch self {
            case .supported: "Supported"
            case .preview: "Preview"
            case .comingSoon: "Coming soon"
            case .notSupported: "Not supported"
            }
        }
    }

    public var id: String
    public var name: String
    public var group: Group
    /// Popularity rank among open-source agents (1 = most GitHub stars); nil for subscriptions.
    public var rank: Int?
    public var stars: Int?
    public var publisher: String
    public var summary: String
    public var repository: URL?
    public var homepage: URL?
    public var licence: String
    /// How ShadowCode talks to it (checked against the project's docs and source).
    public var route: String
    public var support: Support
    /// Program names looked for on this Mac.
    public var commands: [String]
    /// Extra folders (relative to the home folder) the project's own installer uses.
    public var installFolders: [String]

    /// Said wherever a Preview entry is described (onboarding tile, Agents card).
    public static let previewNote = "Preview: tested only against a stand-in so far; the first real run is yours."

    /// "396k" style star count.
    public var starsLabel: String? {
        guard let stars else { return nil }
        if stars >= 1_000 { return "\(Int((Double(stars) / 1_000).rounded()))k" }
        return "\(stars)"
    }
}

public enum AgentDirectory {
    /// When the star counts below were read (`gh api repos/<repo>`).
    public static let starsCheckedOn = "2026-12-15"

    public static let entries: [DirectoryEntry] = [
        DirectoryEntry(id: "grok", name: "Grok", group: .subscription, rank: nil, stars: nil, publisher: "xAI",
                       summary: "Grok Build, xAI's agent, with your own Grok sign-in. Researches the web and edits files with your approval.",
                       repository: nil, homepage: URL(string: "https://x.ai"), licence: "Proprietary (your subscription)",
                       route: "Grok Build's `grok agent stdio` (Agent Client Protocol)", support: .supported(.grok),
                       commands: ["grok"], installFolders: [".grok/bin"]),
        DirectoryEntry(id: "grokbot", name: "Grok Bot", group: .subscription, rank: nil, stars: nil, publisher: "xAI",
                       summary: "Your Grok app. ShadowCode starts its routines through Grok's official webhook and receives results in a watched folder.",
                       repository: nil, homepage: URL(string: "https://x.ai"), licence: "Proprietary (your subscription)",
                       // Preview: contract-tested against a fake webhook and drop folder; the live
                       // round trip with Grok Bot needs the owner's routine (KNOWN_ISSUES 36, 66).
                       route: "Routine webhook in, local execution and a watched drop folder back", support: .preview(.grokBot),
                       commands: [], installFolders: []),
        DirectoryEntry(id: "openclaw", name: "OpenClaw", group: .openSource, rank: 1, stars: 396_245, publisher: "OpenClaw Foundation",
                       summary: "A personal agent with its own gateway. Runs on this Mac with the local model.",
                       repository: URL(string: "https://github.com/openclaw/openclaw"), homepage: URL(string: "https://openclaw.ai"),
                       licence: "MIT", route: "OpenClaw's ACP bridge and private Gateway", support: .supported(.openclaw),
                       commands: ["openclaw"], installFolders: [".npm-global/bin"]),
        DirectoryEntry(id: "hermes", name: "Hermes Agent", group: .openSource, rank: 2, stars: 272_853, publisher: "Nous Research",
                       summary: "Plans, uses tools and remembers what it learns. Thinks with the local model.",
                       repository: URL(string: "https://github.com/NousResearch/hermes-agent"), homepage: URL(string: "https://hermesagent.com"),
                       licence: "MIT", route: "`hermes acp` (Agent Client Protocol)", support: .supported(.hermes),
                       commands: ["hermes"], installFolders: [".hermes/bin"]),
        DirectoryEntry(id: "opencode", name: "OpenCode", group: .openSource, rank: 3, stars: 233_307, publisher: "Anomaly",
                       summary: "An open-source coding agent for the terminal that works with local models.",
                       repository: URL(string: "https://github.com/anomalyco/opencode"), homepage: URL(string: "https://opencode.ai"),
                       licence: "MIT", route: "`opencode acp` (Agent Client Protocol)", support: .supported(.opencode),
                       commands: ["opencode"], installFolders: [".opencode/bin"]),
        DirectoryEntry(id: "autogpt", name: "AutoGPT", group: .openSource, rank: 4, stars: 188_525, publisher: "Significant Gravitas",
                       summary: "A platform for building and running agent workflows.",
                       repository: URL(string: "https://github.com/Significant-Gravitas/AutoGPT"), homepage: URL(string: "https://agpt.co"),
                       licence: "MIT (classic) and Polyform Shield (platform)", route: "A Docker-hosted web platform with its own server",
                       support: .notSupported("AutoGPT runs as a Docker-hosted web platform, not as an agent ShadowCode can start and talk to on this Mac. Its older Classic agent is no longer supported by its authors."),
                       commands: [], installFolders: []),
        DirectoryEntry(id: "pi", name: "Pi", group: .openSource, rank: 5, stars: 127_263, publisher: "Earendil",
                       summary: "A minimal, extensible coding agent you can drive from other apps.",
                       repository: URL(string: "https://github.com/earendil-works/pi"), homepage: URL(string: "https://pi.dev"),
                       licence: "MIT", route: "Pi's RPC mode (JSON lines over stdio)", support: .supported(.pi),
                       commands: ["pi"], installFolders: [".pi/bin"]),
        DirectoryEntry(id: "openhands", name: "OpenHands", group: .openSource, rank: 6, stars: 95_602, publisher: "OpenHands",
                       summary: "An open platform for software agents that write code, run commands and browse.",
                       repository: URL(string: "https://github.com/OpenHands/OpenHands"), homepage: URL(string: "https://openhands.dev"),
                       licence: "MIT", route: "OpenHands' agent server (being checked)", support: .comingSoon,
                       commands: ["openhands"], installFolders: []),
        DirectoryEntry(id: "openinterpreter", name: "Open Interpreter", group: .openSource, rank: 7, stars: 69_077, publisher: "Open Interpreter",
                       summary: "Lets a model run code on your computer to get things done, with local models.",
                       repository: URL(string: "https://github.com/openinterpreter/openinterpreter"), homepage: URL(string: "https://www.openinterpreter.com"),
                       licence: "Apache-2.0", route: "`interpreter app-server` (Codex app-server protocol)",
                       // Its ACP mode was rejected (D36): permission requests there carry no file, diff
                       // or command. The app-server's approval requests do, via the item they refer to.
                       support: .supported(.openinterpreter),
                       commands: ["interpreter"], installFolders: [".openinterpreter/bin"]),
        DirectoryEntry(id: "goose", name: "goose", group: .openSource, rank: 8, stars: 57_713, publisher: "Agentic AI Foundation",
                       summary: "An extensible agent that can load local models itself.",
                       repository: URL(string: "https://github.com/aaif-goose/goose"), homepage: URL(string: "https://goose-docs.ai"),
                       licence: "Apache-2.0", route: "`goose acp` (Agent Client Protocol)", support: .supported(.goose),
                       commands: ["goose"], installFolders: []),
        DirectoryEntry(id: "nanobot", name: "nanobot", group: .openSource, rank: 9, stars: 50_778, publisher: "HKUDS",
                       summary: "A lightweight personal agent that works with OpenAI-compatible local models.",
                       repository: URL(string: "https://github.com/HKUDS/nanobot"), homepage: URL(string: "https://nanobot.wiki"),
                       licence: "MIT", route: "nanobot's ACP server, through ShadowCode's approval gate",
                       // nanobot's own ACP never asks before a tool runs (0.5.1); the gate adds the asks (D39).
                       support: .supported(.nanobot),
                       commands: ["nanobot"], installFolders: []),
    ]

    public static var subscriptions: [DirectoryEntry] { entries.filter { $0.group == .subscription } }
    /// Open-source entries in rank order.
    public static var openSource: [DirectoryEntry] {
        entries.filter { $0.group == .openSource }.sorted { ($0.rank ?? .max) < ($1.rank ?? .max) }
    }
    public static func entry(_ id: String) -> DirectoryEntry? { entries.first { $0.id == id } }
    public static func entry(for kind: AgentKind) -> DirectoryEntry? { entries.first { $0.support.kind == kind || $0.id == kind.rawValue } }

    /// Entries that are preselected in onboarding when they're installed (owner: Hermes and OpenClaw).
    public static let preselected: Set<String> = ["hermes", "openclaw"]
}

/// Finds agents on this Mac without running them: a program with the entry's name in the
/// person's PATH, the usual install folders, or ShadowCode's own runtimes folder. Supported
/// agents are checked again by their adapter (which also checks the version) when connected.
public struct AgentLocator: Sendable {
    public var home: URL
    public var pathDirectories: [String]
    public var runtimes: URL?
    /// See `ExecutableSearch.sharedFolders`.
    public var sharedFolders: [String]

    public init(home: URL, path: String? = ProcessInfo.processInfo.environment["PATH"], runtimes: URL? = nil,
                sharedFolders: [String] = ExecutableSearch.sharedFolders) {
        self.home = home
        self.pathDirectories = (path ?? "").split(separator: ":").map(String.init).filter { $0.hasPrefix("/") }
        self.runtimes = runtimes
        self.sharedFolders = sharedFolders
    }

    /// Folders searched, in order, without duplicates.
    public func folders(for entry: DirectoryEntry) -> [String] {
        var result: [String] = []
        var seen = Set<String>()
        func add(_ path: String) { if seen.insert(path).inserted { result.append(path) } }
        if let runtimes { add(runtimes.appendingPathComponent(entry.id).appendingPathComponent("bin").path) }
        for folder in entry.installFolders { add(home.appendingPathComponent(folder).path) }
        for folder in [".local/bin", ".bun/bin", ".npm-global/bin", ".cargo/bin"] { add(home.appendingPathComponent(folder).path) }
        for folder in pathDirectories { add(folder) }
        for folder in sharedFolders { add(folder) }
        return result
    }

    /// The first executable found for the entry, or nil.
    public func locate(_ entry: DirectoryEntry) -> URL? {
        let manager = FileManager.default
        for folder in folders(for: entry) {
            for command in entry.commands {
                let path = (folder as NSString).appendingPathComponent(command)
                var isDirectory: ObjCBool = false
                if manager.fileExists(atPath: path, isDirectory: &isDirectory), !isDirectory.boolValue, manager.isExecutableFile(atPath: path) {
                    return URL(fileURLWithPath: path)
                }
            }
        }
        return nil
    }

    public func locateAll(_ entries: [DirectoryEntry] = AgentDirectory.entries) -> [String: URL] {
        var found: [String: URL] = [:]
        for entry in entries { if let url = locate(entry) { found[entry.id] = url } }
        return found
    }
}
