import Foundation
import Security

public protocol SecretStoring: Sendable {
    func saveSecret(_ value: String, for accountId: UUID) throws
    func readSecret(for accountId: UUID) -> String?
    func deleteSecret(for accountId: UUID)
}

public final class KeychainStore: SecretStoring, Sendable {
    public static let shared = KeychainStore()
    private let service: String
    private let legacyService: String?

    public init(service: String = "com.cadence.credentials", legacyService: String? = "com.aibar.credentials") {
        self.service = service
        self.legacyService = legacyService
    }

    public func saveSecret(_ value: String, for accountId: UUID) throws {
        let account = accountId.uuidString
        let data = Data(value.utf8)

        let deleteQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(deleteQuery as CFDictionary)

        let addQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock
        ]
        let status = SecItemAdd(addQuery as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw KeychainError.unhandledStatus(status)
        }
    }

    public func readSecret(for accountId: UUID) -> String? {
        if let value = readGenericPassword(service: service, account: accountId.uuidString) {
            return value
        }
        if let legacyService, let legacy = readGenericPassword(service: legacyService, account: accountId.uuidString) {
            return legacy
        }
        return nil
    }

    public func deleteSecret(for accountId: UUID) {
        let services = [service, legacyService].compactMap { $0 }
        for svc in services {
            let query: [String: Any] = [
                kSecClass as String: kSecClassGenericPassword,
                kSecAttrService as String: svc,
                kSecAttrAccount as String: accountId.uuidString
            ]
            SecItemDelete(query as CFDictionary)
        }
    }

    /// Read-only helper for external CLI keychain items (e.g. Claude Code-credentials)
    public func readExternalGenericPassword(service: String, account: String? = nil) -> String? {
        readGenericPassword(service: service, account: account)
    }

    private func readGenericPassword(service: String, account: String?) -> String? {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        if let account {
            query[kSecAttrAccount as String] = account
        }
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data else {
            return nil
        }
        return String(data: data, encoding: .utf8)
    }
}

public enum KeychainError: Error, LocalizedError, Sendable {
    case unhandledStatus(OSStatus)

    public var errorDescription: String? {
        switch self {
        case .unhandledStatus(let status):
            return "Keychain error (OSStatus \(status))"
        }
    }
}
