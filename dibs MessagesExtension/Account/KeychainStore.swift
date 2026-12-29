//
//  KeychainStore.swift
//  dibs MessagesExtension
//

import Foundation
import Security

/// Small key-value store for secrets. `KeychainStore` is the real one; tests use an in-memory one.
protocol SecureStore: Sendable {
    func read(account: String) throws -> Data?
    func write(_ data: Data, account: String) throws
    func delete(account: String) throws
}

/// Minimal wrapper around generic-password items that sync through iCloud Keychain.
///
/// Items are written with `kSecAttrSynchronizable = true` and
/// `kSecAttrAccessibleAfterFirstUnlock` (never `...ThisDeviceOnly`, which can't sync),
/// and read with `kSecAttrSynchronizableAny` so both synced and local items match.
struct KeychainStore: SecureStore {
    let service: String
    /// Shared access group, e.g. `TEAMID.com.test.dibs.shared`. Both the container app
    /// and the extension need it in their Keychain Sharing entitlement, or calls fail with -34018.
    let accessGroup: String?

    enum KeychainError: LocalizedError {
        case unexpectedStatus(OSStatus)

        var errorDescription: String? {
            switch self {
            case .unexpectedStatus(let status):
                let message = SecCopyErrorMessageString(status, nil) as String? ?? "Unknown error"
                return "Keychain error \(status): \(message)"
            }
        }
    }

    func read(account: String) throws -> Data? {
        assertNotOnMainThread()
        var query = baseQuery(account: account)
        query[kSecAttrSynchronizable] = kSecAttrSynchronizableAny
        query[kSecReturnData] = true
        query[kSecMatchLimit] = kSecMatchLimitOne

        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        switch status {
        case errSecSuccess:
            return result as? Data
        case errSecItemNotFound:
            return nil
        default:
            throw KeychainError.unexpectedStatus(status)
        }
    }

    func write(_ data: Data, account: String) throws {
        assertNotOnMainThread()
        var item = baseQuery(account: account)
        item[kSecAttrSynchronizable] = true
        item[kSecAttrAccessible] = kSecAttrAccessibleAfterFirstUnlock
        item[kSecValueData] = data

        var status = SecItemAdd(item as CFDictionary, nil)
        if status == errSecDuplicateItem {
            var query = baseQuery(account: account)
            query[kSecAttrSynchronizable] = kSecAttrSynchronizableAny
            status = SecItemUpdate(query as CFDictionary, [kSecValueData: data] as CFDictionary)
        }
        guard status == errSecSuccess else { throw KeychainError.unexpectedStatus(status) }
    }

    func delete(account: String) throws {
        assertNotOnMainThread()
        var query = baseQuery(account: account)
        query[kSecAttrSynchronizable] = kSecAttrSynchronizableAny
        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeychainError.unexpectedStatus(status)
        }
    }

    /// Keychain calls block the calling thread, so the UI would hang. Call these from a
    /// `@concurrent` function (see `AccountKeyStore`). Checked in debug builds only.
    private func assertNotOnMainThread() {
        assert(!Thread.isMainThread, "Keychain call on the main thread would block the UI")
    }

    private func baseQuery(account: String) -> [CFString: Any] {
        var query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: account,
        ]
        if let accessGroup {
            query[kSecAttrAccessGroup] = accessGroup
        }
        return query
    }
}

extension KeychainStore {
    /// The shared access group from Info.plist (`DibsKeychainAccessGroup`), which the build
    /// fills in as `$(AppIdentifierPrefix)com.test.dibs.shared`.
    static var sharedAccessGroup: String? {
        Bundle.main.object(forInfoDictionaryKey: "DibsKeychainAccessGroup") as? String
    }
}
