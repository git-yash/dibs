//
//  AccountModelTests.swift
//  dibsTests
//

import Foundation
import Testing

@MainActor
struct AccountModelTests {
    let keychain = InMemorySecureStore()
    let server = InMemorySecureStore()

    @Test func newUserIsAskedForAName() async {
        let device = makeDevice(keychain: keychain, server: server)
        await device.refresh()
        #expect(device.state == .needsName)
    }

    @Test func enteringANameCreatesAnAccount() async throws {
        let device = makeDevice(keychain: keychain, server: server)
        await device.refresh()
        await device.createAccount(displayName: "  Priya \n")

        let account = try #require(device.account)
        #expect(account.displayName == "Priya")
        #expect(try await AccountKeyStore(keychain: keychain).load() != nil)
    }

    @Test func secondDeviceWithSyncedKeychainIsRecognizedWithoutTyping() async throws {
        let phone = makeDevice(keychain: keychain, server: server)
        await phone.createAccount(displayName: "Priya")
        let original = try #require(phone.account)

        // Same keychain contents (synced) and same server, new device.
        let iPad = makeDevice(keychain: keychain, server: server)
        await iPad.refresh()
        #expect(iPad.account == original)
    }

    @Test func deviceWithoutSyncedKeychainLooksNew() async {
        let phone = makeDevice(keychain: keychain, server: server)
        await phone.createAccount(displayName: "Priya")

        // iCloud Keychain off: the new device has an empty keychain.
        let iPad = makeDevice(keychain: InMemorySecureStore(), server: server)
        await iPad.refresh()
        #expect(iPad.state == .needsName)
    }

    @Test func keyThatSyncsLaterIsPickedUpOnTheNextRefresh() async throws {
        let iPadKeychain = InMemorySecureStore()
        let phone = makeDevice(keychain: keychain, server: server)
        await phone.createAccount(displayName: "Priya")

        let iPad = makeDevice(keychain: iPadKeychain, server: server)
        await iPad.refresh()
        #expect(iPad.state == .needsName)

        // The key arrives via iCloud Keychain sync; "Check again" or the next open runs refresh.
        let key = try #require(try await AccountKeyStore(keychain: keychain).load())
        try iPadKeychain.write(key.data, account: "account-key")
        await iPad.refresh()
        #expect(iPad.account == phone.account)
    }

    @Test func retryAfterServerFailureReusesTheSameKey() async throws {
        let failing = AccountModel(keyStore: AccountKeyStore(keychain: keychain),
                                   service: FailingAccountService())
        await failing.createAccount(displayName: "Priya")
        #expect(failing.account == nil)
        #expect(failing.submitError == "Server unavailable")
        #expect(failing.isSubmitting == false)
        let firstKey = try #require(try await AccountKeyStore(keychain: keychain).load())

        let device = makeDevice(keychain: keychain, server: server)
        await device.refresh()
        #expect(device.state == .needsName)
        await device.createAccount(displayName: "Priya")
        #expect(device.account != nil)
        #expect(try await AccountKeyStore(keychain: keychain).load() == firstKey)
    }

    @Test func blankNamesAreIgnoredAndLongNamesTruncated() async throws {
        let device = makeDevice(keychain: keychain, server: server)
        await device.refresh()
        await device.createAccount(displayName: "   ")
        #expect(device.state == .needsName)
        #expect(keychain.count == 0)

        await device.createAccount(displayName: String(repeating: "a", count: 50))
        let account = try #require(device.account)
        #expect(account.displayName.count == AccountModel.maxNameLength)
    }

    @Test func deletingTheAccountSignsOutEveryDevice() async {
        let phone = makeDevice(keychain: keychain, server: server)
        await phone.createAccount(displayName: "Priya")
        await phone.deleteAccount()
        #expect(phone.state == .needsName)
        #expect(server.count == 0)

        let iPad = makeDevice(keychain: keychain, server: server)
        await iPad.refresh()
        #expect(iPad.state == .needsName)
    }

    @Test func keychainIsNeverTouchedOnTheMainThread() async {
        let device = makeDevice(keychain: keychain, server: server)
        await device.refresh()
        await device.createAccount(displayName: "Priya")
        await device.deleteAccount()

        #expect(keychain.accessCount > 0)
        #expect(server.accessCount > 0)
        #expect(keychain.mainThreadAccessCount == 0)
        #expect(server.mainThreadAccessCount == 0)
    }

    @Test func staysOnTheAccountUntilDeletionIsConfirmed() async throws {
        let service = GatedDeleteService(base: LocalAccountService(keychain: server))
        let device = AccountModel(keyStore: AccountKeyStore(keychain: keychain), service: service)
        await device.createAccount(displayName: "Priya")
        let original = try #require(device.account)

        let deletion = Task { await device.deleteAccount() }
        for await _ in service.deleteStarted { break }

        // Server hasn't answered yet: still signed in, showing progress.
        #expect(device.account == original)
        #expect(device.isDeleting)

        // A second tap while deleting does nothing.
        await device.deleteAccount()
        #expect(device.isDeleting)

        service.releaseDelete()
        await deletion.value
        #expect(device.state == .needsName)
        #expect(device.isDeleting == false)
        #expect(try await AccountKeyStore(keychain: keychain).load() == nil)
    }

    @Test func failedDeletionKeepsTheAccountAndShowsAnError() async throws {
        let service = GatedDeleteService(base: LocalAccountService(keychain: server))
        service.failDelete = true
        let device = AccountModel(keyStore: AccountKeyStore(keychain: keychain), service: service)
        await device.createAccount(displayName: "Priya")
        let original = try #require(device.account)

        let deletion = Task { await device.deleteAccount() }
        for await _ in service.deleteStarted { break }
        service.releaseDelete()
        await deletion.value

        #expect(device.account == original)
        #expect(device.isDeleting == false)
        #expect(device.deleteError?.contains("Server unavailable") == true)
        // The key survives, so the user can try again or keep using the account.
        #expect(try await AccountKeyStore(keychain: keychain).load() != nil)
    }

    @Test func keychainErrorShowsAFailure() async {
        keychain.readError = TestError()
        let device = makeDevice(keychain: keychain, server: server)
        await device.refresh()
        #expect(device.state == .failed("Server unavailable"))
    }
}
