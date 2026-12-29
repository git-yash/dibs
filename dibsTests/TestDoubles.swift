//
//  TestDoubles.swift
//  dibsTests
//

import Foundation

/// Stands in for iCloud Keychain. Sharing one instance between two `AccountModel`s
/// simulates two devices whose keychains have already synced.
final class InMemorySecureStore: SecureStore, @unchecked Sendable {
    private let lock = NSLock()
    private var items: [String: Data] = [:]
    private var accesses = 0
    private var mainThreadAccesses = 0
    var readError: (any Error)?

    func read(account: String) throws -> Data? {
        try lock.withLock {
            recordAccess()
            if let readError { throw readError }
            return items[account]
        }
    }

    func write(_ data: Data, account: String) throws {
        lock.withLock {
            recordAccess()
            items[account] = data
        }
    }

    func delete(account: String) throws {
        lock.withLock {
            recordAccess()
            _ = items.removeValue(forKey: account)
        }
    }

    var count: Int { lock.withLock { items.count } }
    var accessCount: Int { lock.withLock { accesses } }
    /// The real Keychain blocks its caller, so it must never be called on the main thread.
    var mainThreadAccessCount: Int { lock.withLock { mainThreadAccesses } }

    /// Call with `lock` held.
    private func recordAccess() {
        accesses += 1
        if Thread.isMainThread { mainThreadAccesses += 1 }
    }
}

struct TestError: LocalizedError {
    var errorDescription: String? { "Server unavailable" }
}

/// A backend whose `register` always fails.
struct FailingAccountService: AccountService {
    func register(displayName: String, keyHash: String) async throws -> Account { throw TestError() }
    func claim(accountKey: AccountKey) async throws -> Account? { nil }
    func deleteAccount(accountKey: AccountKey) async throws {}
}

/// Forwards to a real `LocalAccountService`, but `deleteAccount` waits until the test calls
/// `releaseDelete()`, so a test can look at the UI state while deletion is still in flight.
final class GatedDeleteService: AccountService, @unchecked Sendable {
    let base: LocalAccountService
    let deleteStarted: AsyncStream<Void>
    private let startedContinuation: AsyncStream<Void>.Continuation
    private let release: AsyncStream<Void>
    private let releaseContinuation: AsyncStream<Void>.Continuation
    var failDelete = false

    init(base: LocalAccountService) {
        self.base = base
        (deleteStarted, startedContinuation) = AsyncStream.makeStream()
        (release, releaseContinuation) = AsyncStream.makeStream()
    }

    func releaseDelete() { releaseContinuation.yield() }

    func register(displayName: String, keyHash: String) async throws -> Account {
        try await base.register(displayName: displayName, keyHash: keyHash)
    }

    func claim(accountKey: AccountKey) async throws -> Account? {
        try await base.claim(accountKey: accountKey)
    }

    func deleteAccount(accountKey: AccountKey) async throws {
        startedContinuation.yield()
        for await _ in release { break }
        if failDelete { throw TestError() }
        try await base.deleteAccount(accountKey: accountKey)
    }
}

/// One simulated device: its own model, but keychain and server shared with other devices.
@MainActor
func makeDevice(keychain: InMemorySecureStore, server: InMemorySecureStore) -> AccountModel {
    AccountModel(keyStore: AccountKeyStore(keychain: keychain),
                 service: LocalAccountService(keychain: server))
}
