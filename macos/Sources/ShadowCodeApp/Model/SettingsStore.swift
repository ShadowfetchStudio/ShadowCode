import Foundation

/// Where the app model keeps the few choices it remembers between launches: the open
/// room, the inspector, the menu bar item, the Quick Chat room, what Memory shows and a
/// closed Undo banner.
///
/// The app uses the standard settings. A test gives the model a store of its own, so a
/// test run reads nothing from, and leaves nothing in, the settings of the program that
/// runs the tests.
public protocol SettingsStore: AnyObject {
    func object(forKey key: String) -> Any?
    func string(forKey key: String) -> String?
    func bool(forKey key: String) -> Bool
    func set(_ value: Any?, forKey key: String)
}

extension UserDefaults: SettingsStore {}
