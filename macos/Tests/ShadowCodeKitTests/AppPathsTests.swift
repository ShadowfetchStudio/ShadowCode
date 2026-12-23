import Foundation
import Testing
import ShadowCodeKit

/// Which data folder a copy of ShadowCode uses. Only the answer is looked at: nothing is
/// created, and every identifier but the two real ones is made up.
@Suite struct AppPathsTests {
    static let released = "com.shadowfetch.shadowcode"
    static let testBuild = "com.shadowfetch.shadowcode.test"
    static let madeUp = "com.example.made-up"
    /// A full path that is never created.
    static let privateLibrary = NSTemporaryDirectory() + "sc-private-library-\(UUID().uuidString.prefix(8))"

    /// The answer for a copy with this identifier and environment.
    private func paths(_ bundleID: String?, _ environment: [String: String],
                       accountHome: URL? = URL(fileURLWithPath: "/Users/made-up-person")) throws -> AppPaths {
        try AppPaths.standard(bundleID: bundleID, environment: environment, accountHome: accountHome)
    }

    /// The data folder's name, or nil when the copy is refused.
    private func folder(_ bundleID: String?, _ environment: [String: String] = [:]) -> String? {
        (try? paths(bundleID, environment))?.root.lastPathComponent
    }

    // MARK: SC-082

    @Test func onlyTheReleasedAppUsesTheRealLibrary() {
        #expect(folder(Self.released) == "ShadowCode")
        #expect(folder(Self.testBuild) == "ShadowCode.test")
        #expect(folder("com.example.made-up.test") == "ShadowCode.test")
        // A build with no identifier (`swift run`, the bare program) and every other copy.
        #expect(folder(nil) == "ShadowCode.dev")
        #expect(folder("") == "ShadowCode.dev")
        #expect(folder(Self.madeUp) == "ShadowCode.dev")
        #expect(folder(Self.released + ".dev") == "ShadowCode.dev")
        #expect(folder(Self.released + "2") == "ShadowCode.dev")
        #expect(folder("com.example." + Self.released) == "ShadowCode.dev")
    }

    @Test(arguments: ["", "relative/library", "./library", "~/library", " /library"])
    func aLibraryPathThatIsNotFullStopsTheCopy(_ value: String) {
        for bundleID in [nil, Self.madeUp, Self.testBuild] {
            #expect(folder(bundleID, ["SHADOWCODE_HOME": value]) == nil,
                    "SHADOWCODE_HOME=\"\(value)\" must not fall back to another folder")
        }
    }

    @Test func aFullLibraryPathIsUsedAsGiven() {
        for bundleID in [nil, Self.madeUp, Self.testBuild] {
            #expect((try? paths(bundleID, ["SHADOWCODE_HOME": Self.privateLibrary]))?.root.path == Self.privateLibrary)
        }
    }

    @Test func theRefusalSaysWhatToChange() {
        do {
            _ = try paths(Self.testBuild, ["SHADOWCODE_HOME": "relative/library"])
            Issue.record("A relative SHADOWCODE_HOME was accepted")
        } catch {
            #expect(error.localizedDescription.contains("SHADOWCODE_HOME"))
            #expect(error.localizedDescription.contains("full path"))
        }
    }

    /// Every spelling of a stand-in for the released app's folder. The real one is not looked at.
    @Test func noOtherCopyIsGivenTheReleasedAppsLibrary() throws {
        let manager = FileManager.default, folder = temporaryDirectory()
        let person = folder.appendingPathComponent("person"), support = person.appendingPathComponent("Library/Application Support")
        let real = support.appendingPathComponent("ShadowCode"), link = folder.appendingPathComponent("link")
        try manager.createDirectory(at: real.appendingPathComponent("Agents"), withIntermediateDirectories: true)
        try manager.createSymbolicLink(at: link, withDestinationURL: real)
        let supportLink = folder.appendingPathComponent("support")
        try manager.createSymbolicLink(at: supportLink, withDestinationURL: support)
        func refused(_ bundleID: String?, _ path: String) -> Bool {
            (try? paths(bundleID, ["SHADOWCODE_HOME": path], accountHome: person)) == nil
        }
        for bundleID in [nil, Self.madeUp, Self.testBuild] {
            for path in [real.path, real.path + "/", link.path, support.path + "/shadowcode", support.path + "/./x/../ShadowCode",
                         supportLink.path + "/ShadowCode", real.path + "/Agents", real.path + "/not/made/yet", link.path + "/new"] {
                #expect(refused(bundleID, path), "\(path) is the released app's library")
            }
            // Beside it, around it and elsewhere are other folders.
            for path in [real.path + ".test", support.path, supportLink.path + "/other", folder.path + "/new/library"] {
                #expect(!refused(bundleID, path), "\(path) is not the released app's library")
            }
        }
        // Also before the released app has made its folder, and through a link above it.
        try manager.removeItem(at: real)
        for path in [real.path, support.path + "/SHADOWCODE/inside", supportLink.path + "/ShadowCode"] {
            #expect(refused(Self.testBuild, path), "\(path) would become the released app's library")
        }
    }

    /// The folder this copy's Foundation would name counts too, also when the account record can't be read.
    @Test func theReleasedAppsLibraryIsAlsoKnownWithoutTheAccountRecord() throws {
        let real = try paths(Self.released, [:]).root.path
        for account in [nil, URL(fileURLWithPath: "/Users/made-up-person")] {
            #expect((try? paths(Self.testBuild, ["SHADOWCODE_HOME": real], accountHome: account)) == nil)
        }
    }

    // MARK: SC-083

    @Test func theReleasedAppRefusesAPrivateHomeFolder() throws {
        // macOS follows CFFIXED_USER_HOME for the library, but not for saved keys. An empty value
        // makes it the library folder of the whole Mac.
        for home in ["/made-up/run/home", "relative/home", ""] {
            #expect(folder(Self.released, ["CFFIXED_USER_HOME": home]) == nil)
            #expect(folder(Self.released, ["CFFIXED_USER_HOME": home, "HOME": home]) == nil)
        }
        #expect((try? paths(Self.released, ["CFFIXED_USER_HOME": "/made-up/run/home"], accountHome: nil)) == nil)
        do {
            _ = try paths(Self.released, ["CFFIXED_USER_HOME": "/made-up/run/home"])
        } catch {
            #expect(error.localizedDescription.contains("CFFIXED_USER_HOME"))
        }
        // The person's own home moves nothing.
        for home in ["/Users/made-up-person", "/Users/made-up-person/"] {
            #expect(folder(Self.released, ["CFFIXED_USER_HOME": home]) == "ShadowCode")
        }
        // Test builds and other copies are given one by the scripts.
        for bundleID in [nil, Self.madeUp, Self.testBuild] {
            #expect(folder(bundleID, ["CFFIXED_USER_HOME": "/made-up/run/home", "SHADOWCODE_HOME": Self.privateLibrary]) != nil)
        }
    }

    @Test func theReleasedAppRefusesAPrivateLibrary() {
        // Its settings and saved keys stay the person's real ones wherever the library is.
        #expect(folder(Self.released, ["SHADOWCODE_HOME": Self.privateLibrary]) == nil)
        #expect(folder(Self.released, ["SHADOWCODE_HOME": ""]) == nil)
        #expect(folder(Self.released, ["SHADOWCODE_HOME": "relative/library"]) == nil)
        // Without the variable it opens its own library as before.
        #expect(folder(Self.released, ["HOME": "/made-up/home"]) == "ShadowCode")
        // Test builds and other copies may still be given a private library.
        let name = URL(fileURLWithPath: Self.privateLibrary).lastPathComponent
        #expect(folder(Self.testBuild, ["SHADOWCODE_HOME": Self.privateLibrary]) == name)
        #expect(folder(Self.madeUp, ["SHADOWCODE_HOME": Self.privateLibrary]) == name)
    }

    @Test func theReleasedAppsRefusalNamesTheVariableAndTheTestBuild() {
        do {
            _ = try paths(Self.released, ["SHADOWCODE_HOME": Self.privateLibrary])
            Issue.record("The released app accepted a private library")
        } catch {
            #expect(error.localizedDescription.contains("SHADOWCODE_HOME"))
            #expect(error.localizedDescription.contains("test build"))
        }
    }
}
