import Foundation
import Testing
@testable import ShadowCodeApp

/// Keeps the Help menu, the Help page and the repository's customer documents in step.
struct HelpDocumentsTests {
    static let repository = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    static func text(_ path: String) throws -> String {
        try String(contentsOf: repository.appendingPathComponent(path), encoding: .utf8)
    }

    /// The anchors GitHub gives a Markdown page's headings.
    static func anchors(_ markdown: String) -> Set<String> {
        var fenced = false
        var found: Set<String> = []
        for line in markdown.components(separatedBy: "\n") {
            if line.hasPrefix("```") { fenced.toggle() }
            guard !fenced, line.hasPrefix("#") else { continue }
            let title = line.drop { $0 == "#" }.trimmingCharacters(in: .whitespaces).lowercased()
            let kept = title.filter { $0.isLetter || $0.isNumber || $0 == " " || $0 == "-" || $0 == "_" }
            found.insert(kept.replacingOccurrences(of: " ", with: "-"))
        }
        return found
    }

    @Test func helpMenuLinksOpenPagesThatExist() throws {
        #expect(HelpLink.allCases.map(\.title) == ["Release Notes", "Download Updates", "Report a Problem"])
        let project = "https://github.com/ShadowfetchStudio/ShadowCode/"
        for link in HelpLink.allCases {
            let address = link.url.absoluteString
            #expect(address.hasPrefix(project), "\(address)")
            #expect(link.url.query == nil)
            guard address.hasPrefix(project + "blob/main/") else {
                #expect(address == project + "releases")
                continue
            }
            let page = String(link.url.path.dropFirst("/ShadowfetchStudio/ShadowCode/blob/main/".count))
            let markdown = try Self.text(page)
            if let anchor = link.url.fragment { #expect(Self.anchors(markdown).contains(anchor), "\(page)#\(anchor)") }
        }
    }

    @Test func helpExplainsUpdatesProblemsAndRemoval() throws {
        let help = try Self.text("macos/Resources/Help.html")
        for link in HelpLink.allCases { #expect(help.contains("<b>Help › \(link.title)</b>")) }
        #expect(help.contains(">Get help</h2>"))
        #expect(help.contains(">Remove ShadowCode</h2>"))
        #expect(help.contains("~/Library/Application Support/ShadowCode"))
        let readme = try Self.text("README.md")
        #expect(readme.contains("SECURITY.md#supported-versions-and-reporting"))
        let guide = try Self.text("docs/USER_GUIDE.md")
        for page in [help, guide, readme] {
            #expect(page.contains("~/Library/Preferences/com.shadowfetch.shadowcode.plist"))
            #expect(page.contains("file references"))
            #expect(page.contains("file names and paths"))
            #expect(page.contains("Recipients"))
        }
        #expect(!help.contains("Attach files again after reopening"))
        #expect(!guide.contains("Attach `shadowcode.log`"))
        #expect(guide.contains("Remote access omits the log but can include runs"))
    }

    /// People meet Install and First run before notes about builds and test rounds, and only actions that exist.
    @Test func theReadmeStartsWithInstallingAndNamesRealActions() throws {
        let readme = try Self.text("README.md")
        let install = try #require(readme.range(of: "\n### Install on a Mac\n")), first = try #require(readme.range(of: "\n### First run\n"))
        let notes = try #require(readme.range(of: "[Round 28](.ai-learning/CRUCIBLE_R28.md)"))
        #expect(install.lowerBound < first.lowerBound && first.lowerBound < notes.lowerBound)
        for words in ["Round ", "tests passed", ".ai-learning/"] { #expect(!readme[..<install.lowerBound].contains(words), "“\(words)” stands before Install") }
        #expect(!readme.contains("Open Models"), "setup has no such action")
        let source = try Self.text("macos/Sources/ShadowCodeApp/Views/OnboardingView.swift")
        for action in ["Sign in to Grok", "Set Up Grok Bot…", "Check Again"] {
            #expect(source.contains("Button(\"\(action)\")") && readme[first.lowerBound...].contains(action), "\(action)")
        }
    }

    @Test func theMacGuideCoversMemoryModelsAndRemoval() throws {
        let guide = try Self.text("docs/USER_GUIDE.md")
        let older = try #require(guide.range(of: "\n## Earlier desktop workflow\n"))
        let mac = guide[..<older.lowerBound]
        func section(_ title: String) throws -> Substring {
            let start = try #require(mac.range(of: "\n## \(title)\n"), "the Mac guide has no \(title)")
            return mac[start.upperBound...].prefix(upTo: mac[start.upperBound...].range(of: "\n## ")?.lowerBound ?? mac.endIndex)
        }
        // Each name is one the app shows.
        for (title, views, names) in [("Memory on Mac", ["RoomView", "ActivityInboxMemory"], ["Remember This…", "New Memory", "Awaiting Review", "Approve", "Reject", "Show All", "Export"]),
                                      ("Models on Mac", ["ModelsView"], ["Download…", "Use a File on This Mac…", "Unload Now", "Delete…"])] {
            let text = try section(title)
            let source = try views.map { try Self.text("macos/Sources/ShadowCodeApp/Views/\($0).swift") }.joined()
            for name in names { #expect(text.contains("**\(name)**") && source.contains("\"\(name)\""), "\(title): \(name)") }
        }
        let removal = try section("Remove ShadowCode from a Mac")
        for words in ["~/Library/Application Support/ShadowCode", "ShadowCode:", "~/ShadowCode Drop", "can't be undone"] { #expect(removal.contains(words), "\(words)") }
    }

    @Test func documentsNameTheShortcutsTheAppUses() throws {
        for page in ["README.md", "macos/Resources/Help.html"] {
            let text = try Self.text(page)
            #expect(!text.contains("⌘⌫"), "\(page) names a Deny shortcut that does nothing")
            #expect(text.contains("⌘D"))
            #expect(!text.contains("(Command-Z)"))
            #expect(text.contains("dangerous"), "\(page) must say when Hermes asks before a command")
        }
    }

    /// Help › Release Notes opens this file. What people meet on screen is described there.
    @Test func releaseNotesDescribeWhatPeopleSee() throws {
        let notes = try Self.text("CHANGELOG.md")
        for words in ["already open with this library", "Restore Copy", "Report a Problem", "Continue While Downloading", "dangerous", "Show All", "Locate"] {
            #expect(notes.contains(words), "the release notes don't mention “\(words)”")
        }
    }

    /// Links between the customer pages lead to files and headings that exist.
    @Test(arguments: ["README.md", "SECURITY.md", "CONTRIBUTING.md", "docs/USER_GUIDE.md", "docs/RELEASING.md"])
    func localLinksResolve(page: String) throws {
        let text = try Self.text(page)
        let base = Self.repository.appendingPathComponent(page).deletingLastPathComponent()
        let pattern = try NSRegularExpression(pattern: #"\]\(([^)\s]+)\)"#)
        var checked = 0
        for match in pattern.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
            guard let range = Range(match.range(at: 1), in: text) else { continue }
            let target = String(text[range])
            if target.contains("://") || target.hasPrefix("mailto:") { continue }
            let parts = target.split(separator: "#", maxSplits: 1, omittingEmptySubsequences: false).map(String.init)
            let file = parts[0].isEmpty ? Self.repository.appendingPathComponent(page) : base.appendingPathComponent(parts[0]).standardizedFileURL
            checked += 1
            guard FileManager.default.fileExists(atPath: file.path) else {
                Issue.record("\(page) links to a missing file: \(target)")
                continue
            }
            if parts.count == 2, file.pathExtension == "md" {
                let anchors = Self.anchors(try String(contentsOf: file, encoding: .utf8))
                #expect(anchors.contains(parts[1]), "\(page) links to a missing heading: \(target)")
            }
        }
        #expect(checked > 0)
    }

    @Test func currentMacVersionIsTheSameEverywhere() throws {
        let plist = try Self.text("macos/Resources/Info.plist.in")
        let key = try #require(plist.range(of: "<key>CFBundleShortVersionString</key><string>"))
        let version = String(plist[key.upperBound...].prefix { $0 != "<" })
        #expect(try Self.text("docs/RELEASING.md").contains("The current Mac release is\n[**\(version)**]"))
        #expect(try Self.text("README.md").contains("ShadowCode **\(version)** for Mac is the current release"))
    }

    /// Private reporting can be switched off on GitHub, so the policy needs a second way.
    @Test func securityPolicyHasAWayToReportWhenThePrivatePageIsOff() throws {
        let text = try Self.text("SECURITY.md")
        let end = try #require(text.range(of: "\n## ShadowCode 3 for Mac\n"))
        let reporting = text[..<end.lowerBound]
        #expect(reporting.contains("security/advisories/new"))
        #expect(reporting.contains("does not accept a report"))
        #expect(reporting.contains("ShadowCode/issues"))
        #expect(reporting.contains("Don't describe the problem there"))
    }

    @Test func securityPolicyCoversTheMacAppFirst() throws {
        let text = try Self.text("SECURITY.md")
        let mac = try #require(text.range(of: "\n## ShadowCode 3 for Mac\n"))
        let older = try #require(text.range(of: "\n# ShadowCode 2.x for Linux and Windows\n"))
        #expect(mac.lowerBound < older.lowerBound)
        let section = text[mac.lowerBound..<older.lowerBound]
        for subject in ["App Sandbox", "Keychain", "127.0.0.1", "webhook", "not notarized", "Hermes Agent"] {
            #expect(section.contains(subject), "\(subject)")
        }
        #expect(!section.contains("bwrap"))
        let linux = try #require(text.range(of: "as your Linux user"))
        #expect(older.lowerBound < linux.lowerBound)
    }
}
