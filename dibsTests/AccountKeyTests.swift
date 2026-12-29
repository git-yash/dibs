//
//  AccountKeyTests.swift
//  dibsTests
//

import Foundation
import Testing

struct AccountKeyTests {
    @Test func generatesThirtyTwoRandomBytes() throws {
        let first = try AccountKey.generate()
        let second = try AccountKey.generate()
        #expect(first.data.count == 32)
        #expect(first != second)
    }

    @Test func hashIsStableHexSHA256() {
        let key = AccountKey(data: Data(repeating: 0, count: 32))
        // SHA-256 of 32 zero bytes.
        #expect(key.hash == "66687aadf862bd776c8fc18b8e9f8e20089714856ee233b3902a591d0d5f2925")
        #expect(key.hash == key.hash)
    }

    @Test func loadOrCreateReusesTheSameKey() async throws {
        let store = AccountKeyStore(keychain: InMemorySecureStore())
        #expect(try await store.load() == nil)

        let created = try await store.loadOrCreate()
        #expect(try await store.loadOrCreate() == created)
        #expect(try await store.load() == created)

        try await store.delete()
        #expect(try await store.load() == nil)
    }

    @Test func ignoresStoredDataOfTheWrongLength() async throws {
        let keychain = InMemorySecureStore()
        try keychain.write(Data([1, 2, 3]), account: "account-key")
        #expect(try await AccountKeyStore(keychain: keychain).load() == nil)
    }
}
