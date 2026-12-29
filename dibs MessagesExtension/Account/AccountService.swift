//
//  AccountService.swift
//  dibs MessagesExtension
//

import Foundation

struct Account: Codable, Equatable, Sendable {
    let id: UUID
    var displayName: String
}

/// The backend calls the name-only account flow needs.
/// These map to the planned Supabase Edge Functions `register` and `claim`.
protocol AccountService: Sendable {
    /// Creates an account for a new user. Only the key's hash leaves the device.
    func register(displayName: String, keyHash: String) async throws -> Account
    /// Looks up the account for a key found in iCloud Keychain and links this device to it.
    /// Returns nil if the server doesn't know the key.
    func claim(accountKey: AccountKey) async throws -> Account?
    /// Removes the account and its data.
    func deleteAccount(accountKey: AccountKey) async throws
}

/// Stand-in until the Supabase backend exists.
///
/// It keeps each account in its own synchronizable Keychain item keyed by `key_hash`, so the
/// flow can already be tested across two devices on the same Apple Account.
/// Replace with a Supabase-backed service; the rest of the app only sees `AccountService`.
/// Its methods are `@concurrent` for the same reason as `AccountKeyStore`'s: Keychain calls block.
struct LocalAccountService: AccountService {
    let keychain: any SecureStore

    init(keychain: any SecureStore = KeychainStore(service: "com.test.dibs.account-stub",
                                                   accessGroup: KeychainStore.sharedAccessGroup)) {
        self.keychain = keychain
    }

    @concurrent func register(displayName: String, keyHash: String) async throws -> Account {
        let account = Account(id: UUID(), displayName: displayName)
        try keychain.write(JSONEncoder().encode(account), account: keyHash)
        return account
    }

    @concurrent func claim(accountKey: AccountKey) async throws -> Account? {
        guard let data = try keychain.read(account: accountKey.hash) else { return nil }
        return try JSONDecoder().decode(Account.self, from: data)
    }

    @concurrent func deleteAccount(accountKey: AccountKey) async throws {
        try keychain.delete(account: accountKey.hash)
    }
}
