import Foundation
import Security

// MARK: - KeychainManager

class KeychainManager {
    static let shared = KeychainManager()
    private let service = "com.opentunnel.ssh"

    // MARK: - Save

    @discardableResult
    func savePassword(_ password: String, for tunnelID: UUID) -> Bool {
        let account = tunnelID.uuidString
        guard let data = password.data(using: .utf8) else { return false }

        // 先尝试更新
        let updateQuery: [CFString: Any] = [
            kSecClass:            kSecClassGenericPassword,
            kSecAttrService:      service,
            kSecAttrAccount:      account
        ]
        let updateAttributes: [CFString: Any] = [
            kSecValueData: data
        ]
        let updateStatus = SecItemUpdate(updateQuery as CFDictionary, updateAttributes as CFDictionary)

        if updateStatus == errSecItemNotFound {
            // 新增
            let addQuery: [CFString: Any] = [
                kSecClass:            kSecClassGenericPassword,
                kSecAttrService:      service,
                kSecAttrAccount:      account,
                kSecValueData:        data,
                kSecAttrLabel:        "OpenTunnel SSH Password",
                kSecAttrAccessible:   kSecAttrAccessibleWhenUnlocked
            ]
            return SecItemAdd(addQuery as CFDictionary, nil) == errSecSuccess
        }
        return updateStatus == errSecSuccess
    }

    // MARK: - Load

    func loadPassword(for tunnelID: UUID) -> String? {
        let query: [CFString: Any] = [
            kSecClass:              kSecClassGenericPassword,
            kSecAttrService:        service,
            kSecAttrAccount:        tunnelID.uuidString,
            kSecReturnData:         true,
            kSecMatchLimit:         kSecMatchLimitOne
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess,
              let data = result as? Data,
              let password = String(data: data, encoding: .utf8) else {
            return nil
        }
        return password
    }

    // MARK: - Delete

    @discardableResult
    func deletePassword(for tunnelID: UUID) -> Bool {
        let query: [CFString: Any] = [
            kSecClass:        kSecClassGenericPassword,
            kSecAttrService:  service,
            kSecAttrAccount:  tunnelID.uuidString
        ]
        return SecItemDelete(query as CFDictionary) == errSecSuccess
    }

    // MARK: - Passphrase for Private Key

    @discardableResult
    func savePassphrase(_ passphrase: String, for tunnelID: UUID) -> Bool {
        savePassword(passphrase, for: tunnelID)
    }

    func loadPassphrase(for tunnelID: UUID) -> String? {
        loadPassword(for: tunnelID)
    }
}
