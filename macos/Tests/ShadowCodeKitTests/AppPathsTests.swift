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
    private func paths(_ bundleID: String?, _ environment: [String: String]) throws -> AppPaths {
        let standard: (String?, [String: String]) throws -> AppPaths = AppPaths.standard(bundleID:environment:)
        return try standard(bundleID, environment)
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

    // MARK: SC-083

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
