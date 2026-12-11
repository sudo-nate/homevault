import Foundation
import Security

/// Where Home Assistant lives and how the app proves it is allowed in.
/// The host is a plain setting; the long-lived token never leaves the
/// macOS Keychain, and never lands in UserDefaults or the SwiftData store.
@MainActor
@Observable
final class HomeAssistantSettings {
    static let defaultHost = "homeassistant.local:8123"
    private static let hostKey = "ha.host"

    var host: String {
        get { UserDefaults.standard.string(forKey: Self.hostKey) ?? Self.defaultHost }
        set {
            let clean = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
            UserDefaults.standard.set(clean.isEmpty ? Self.defaultHost : clean, forKey: Self.hostKey)
        }
    }

    var token: String? {
        get { HomeAssistantKeychain.readToken() }
        set {
            guard let value = newValue?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !value.isEmpty else {
                HomeAssistantKeychain.deleteToken()
                return
            }
            HomeAssistantKeychain.saveToken(value)
        }
    }

    /// True when a discovery run has somewhere to connect to.
    var isConfigured: Bool {
        !host.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && (token ?? "").isEmpty == false
    }

    /// Forgets the host and the token.
    func disconnect() {
        UserDefaults.standard.removeObject(forKey: Self.hostKey)
        HomeAssistantKeychain.deleteToken()
    }
}

/// The token lives in one generic-password Keychain item, readable only by
/// this app while the Mac is unlocked.
enum HomeAssistantKeychain {
    private static let service = "HomeVault"
    private static let account = "home-assistant-token"

    static func readToken() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data else {
            return nil
        }
        return String(data: data, encoding: .utf8)
    }

    @discardableResult
    static func saveToken(_ token: String) -> Bool {
        guard let data = token.data(using: .utf8) else { return false }
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        if SecItemCopyMatching(query as CFDictionary, nil) == errSecSuccess {
            let changes: [String: Any] = [kSecValueData as String: data]
            return SecItemUpdate(query as CFDictionary, changes as CFDictionary) == errSecSuccess
        }
        query[kSecValueData as String] = data
        query[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlocked
        return SecItemAdd(query as CFDictionary, nil) == errSecSuccess
    }

    @discardableResult
    static func deleteToken() -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        let status = SecItemDelete(query as CFDictionary)
        return status == errSecSuccess || status == errSecItemNotFound
    }
}
