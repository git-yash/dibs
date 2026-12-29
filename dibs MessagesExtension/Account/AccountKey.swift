//
//  AccountKey.swift
//  dibs MessagesExtension
//

import Foundation
import Security
import CryptoKit

/// The random secret that proves who a user is across their devices.
/// It lives only in iCloud Keychain; the server stores just `hash`.
struct AccountKey: Equatable, Sendable {
    static let byteCount = 32

    let data: Data

    /// Hex-encoded SHA-256 of the key, sent to the server as `key_hash`.
    var hash: String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    static func generate() throws -> AccountKey {
        var bytes = [UInt8](repeating: 0, count: byteCount)
        let status = SecRandomCopyBytes(kSecRandomDefault, byteCount, &bytes)
        guard status == errSecSuccess else { throw KeychainStore.KeychainError.unexpectedStatus(status) }
        return AccountKey(data: Data(bytes))
    }
}

/// Loads and saves the account key in iCloud Keychain.
///
/// Keychain calls block the calling thread, so every method is `@concurrent`: it runs on the
/// global executor even when awaited from the main actor. (With Approachable Concurrency a plain
/// `async` function would run on the caller's actor and block the UI.)
struct AccountKeyStore: Sendable {
    private static let itemAccount = "account-key"

    let keychain: any SecureStore

    init(keychain: any SecureStore = KeychainStore(service: "com.test.dibs.account",
                                                   accessGroup: KeychainStore.sharedAccessGroup)) {
        self.keychain = keychain
    }

    @concurrent func load() async throws -> AccountKey? {
        guard let data = try keychain.read(account: Self.itemAccount),
              data.count == AccountKey.byteCount else { return nil }
        return AccountKey(data: data)
    }

    /// Reuses the existing key if there is one, so retrying setup never orphans an account.
    @concurrent func loadOrCreate() async throws -> AccountKey {
        if let existing = try await load() { return existing }
        let key = try AccountKey.generate()
        try keychain.write(key.data, account: Self.itemAccount)
        return key
    }

    @concurrent func delete() async throws {
        try keychain.delete(account: Self.itemAccount)
    }
}
