//
//  KeychainStoreTests.swift
//  dibsTests
//
//  Runs against the simulator's real Keychain. It checks how items are stored,
//  not iCloud sync itself, which needs two physical devices.
//

import Foundation
import Security
import Testing

struct KeychainStoreTests {
    // A unique service per test so runs never touch real dibs data or each other.
    let store = KeychainStore(service: "dibs-tests.\(UUID().uuidString)", accessGroup: nil)

    @Test func writeReadOverwriteDelete() throws {
        #expect(try store.read(account: "a") == nil)

        try store.write(Data("one".utf8), account: "a")
        #expect(try store.read(account: "a") == Data("one".utf8))

        try store.write(Data("two".utf8), account: "a")
        #expect(try store.read(account: "a") == Data("two".utf8))

        try store.delete(account: "a")
        #expect(try store.read(account: "a") == nil)
        try store.delete(account: "a") // deleting a missing item is not an error
    }

    @Test func itemsAreMarkedToSyncThroughICloudKeychain() throws {
        try store.write(Data("secret".utf8), account: "a")
        defer { try? store.delete(account: "a") }

        let query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: store.service,
            kSecAttrAccount: "a",
            kSecAttrSynchronizable: kSecAttrSynchronizableAny,
            kSecReturnAttributes: true,
            kSecMatchLimit: kSecMatchLimitOne,
        ]
        var result: CFTypeRef?
        #expect(SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess)
        let attributes = try #require(result as? [CFString: Any])

        #expect(attributes[kSecAttrSynchronizable] as? Bool == true)
        #expect(attributes[kSecAttrAccessible] as? String == kSecAttrAccessibleAfterFirstUnlock as String)
        // With no explicit group, items land in the first entitled group: the one dibs and
        // its extension share. (The test host has the same Keychain Sharing entitlement.)
        let group = try #require(attributes[kSecAttrAccessGroup] as? String)
        #expect(group.hasSuffix(".com.test.dibs.shared"))
    }

    @Test func accountKeyRoundTripsThroughTheRealKeychain() async throws {
        let keyStore = AccountKeyStore(keychain: store)
        defer { try? store.delete(account: "account-key") }

        let key = try await keyStore.loadOrCreate()
        #expect(try await keyStore.load() == key)
    }
}
