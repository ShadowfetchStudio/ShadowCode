import Foundation
import Testing
@testable import ShadowCodeApp
import ShadowCodeKit

/// What a copy of ShadowCode reaches when it starts: saved keys and the home folder its
/// agents run in. Each choice is a small function of the copy's identifier and its
/// environment. Every value here is made up, no Keychain call is made and no program is
/// started.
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
    }
}
