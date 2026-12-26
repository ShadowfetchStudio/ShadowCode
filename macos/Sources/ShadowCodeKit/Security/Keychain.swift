import Foundation
import Security

/// Where secrets live. The protocol lets tests use an in-memory store; the app uses the
/// macOS Keychain and nothing else (no secrets in the database, files, defaults or logs).
public protocol SecretStore: Sendable {
    func read(_ account: String) throws -> String?
    func write(_ value: String, for account: String) throws
    func delete(_ account: String) throws
}

/// Generic passwords in the file-based login Keychain. Existing service and account
/// names must stay readable. The login Keychain's lock and access controls apply.
/// The accessibility attribute does not enforce a data protection class on this backend.
public struct Keychain: SecretStore {
    public let service: String

    public init(service: String) { self.service = service }

    private func base(_ account: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: account,
         kSecUseDataProtectionKeychain as String: false]
    }

    public func read(_ account: String) throws -> String? {
        try Self.validate(account)
        var query = base(account)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        switch status {
        case errSecSuccess:
            guard let data = result as? Data, let text = String(data: data, encoding: .utf8) else {
                throw ShadowError.storage("A saved key could not be read.")
            }
            return text
        case errSecItemNotFound: return nil
        default: throw Self.error(status)
        }
    }

    public func write(_ value: String, for account: String) throws {
        try Self.validate(account)
        let data = Data(value.utf8)
        let update: [String: Any] = [kSecValueData as String: data,
                                     kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]
        let status = SecItemUpdate(base(account) as CFDictionary, update as CFDictionary)
        if status == errSecItemNotFound {
            var add = base(account)
            add.merge(update) { $1 }
            add[kSecAttrLabel as String] = "ShadowCode: \(account)"
            let added = SecItemAdd(add as CFDictionary, nil)
            guard added == errSecSuccess else { throw Self.error(added) }
        } else if status != errSecSuccess {
            throw Self.error(status)
        }
    }

    public func delete(_ account: String) throws {
        try Self.validate(account)
        let status = SecItemDelete(base(account) as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw Self.error(status) }
    }

    static func validate(_ account: String) throws {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "._-:"))
        guard !account.isEmpty, account.count <= 128, account.unicodeScalars.allSatisfy(allowed.contains) else {
            throw ShadowError.invalidInput("Key names may use letters, numbers, dots, dashes and colons.")
        }
    }

    static func error(_ status: OSStatus) -> ShadowError {
        let message = SecCopyErrorMessageString(status, nil) as String? ?? "Keychain error \(status)"
        return .unavailable(reason: "The Keychain refused the request: \(message)",
                            nextStep: "Unlock your login keychain in Keychain Access, then try again.")
    }
}

/// Keys kept in memory and gone when the program ends. For tests, previews, and a test
/// build that runs with a private library (`AppBootstrap.secretStore`).
public final class MemorySecretStore: SecretStore, @unchecked Sendable {
    private let lock = NSLock()
    private var values: [String: String] = [:]
    public init() {}
    public func read(_ account: String) throws -> String? { lock.withLock { values[account] } }
    public func write(_ value: String, for account: String) throws { lock.withLock { values[account] = value } }
    public func delete(_ account: String) throws { _ = lock.withLock { values.removeValue(forKey: account) } }
}

public enum Tokens {
    /// 256 random bits, URL-safe base64.
    public static func random() -> String {
        var bytes = [UInt8](repeating: 0, count: 32)
        let status = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        precondition(status == errSecSuccess, "SecRandomCopyBytes failed")
        return Data(bytes).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
    }

    /// Compares without an early exit, so timing does not reveal how much of a guess matched.
    public static func constantTimeEqual(_ a: String, _ b: String) -> Bool {
        let x = Array(a.utf8), y = Array(b.utf8)
        var difference = UInt8(x.count == y.count ? 0 : 1)
        for index in 0..<max(x.count, y.count) {
            difference |= (index < x.count ? x[index] : 0) ^ (index < y.count ? y[index] : 0)
        }
        return difference == 0
    }
}
