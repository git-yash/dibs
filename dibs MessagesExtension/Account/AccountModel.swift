//
//  AccountModel.swift
//  dibs MessagesExtension
//

import Foundation
import Observation

/// Drives the name-only onboarding: finds the account key in iCloud Keychain,
/// claims the account on launch, or creates one from a display name.
@MainActor
@Observable
final class AccountModel {
    enum State: Equatable {
        /// Checking the Keychain and the server.
        case loading
        /// No account found on this device: ask for a name.
        case needsName
        case ready(Account)
        case failed(String)
    }

    static let maxNameLength = 30

    private(set) var state: State = .loading
    private(set) var isSubmitting = false
    private(set) var submitError: String?
    private(set) var isDeleting = false
    private(set) var deleteError: String?

    private let keyStore: AccountKeyStore
    private let service: any AccountService

    init(keyStore: AccountKeyStore = AccountKeyStore(),
         service: any AccountService = LocalAccountService()) {
        self.keyStore = keyStore
        self.service = service
    }

    var account: Account? {
        if case .ready(let account) = state { return account }
        return nil
    }

    /// Called each time the extension becomes active. Once an account is found this is a no-op;
    /// until then it re-checks, because a key from another device may have synced since.
    func refresh() async {
        if account != nil { return }
        do {
            guard let key = try await keyStore.load(),
                  let account = try await service.claim(accountKey: key) else {
                state = .needsName
                return
            }
            state = .ready(account)
        } catch {
            state = .failed(error.localizedDescription)
        }
    }

    static func cleaned(_ name: String) -> String {
        String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(maxNameLength))
    }

    func createAccount(displayName: String) async {
        let name = Self.cleaned(displayName)
        guard !name.isEmpty, !isSubmitting else { return }
        isSubmitting = true
        submitError = nil
        defer { isSubmitting = false }
        do {
            let key = try await keyStore.loadOrCreate()
            let account = try await service.register(displayName: name, keyHash: key.hash)
            state = .ready(account)
        } catch {
            submitError = error.localizedDescription
        }
    }

    /// Deletes the account on the server, then the key on this device. Backs the in-app
    /// "Delete account" button Apple requires.
    ///
    /// The UI only leaves the account screen once both steps succeed. The server goes first:
    /// deleting the key first and then failing would leave an account nobody can prove they own.
    /// On failure the user stays signed in and sees `deleteError`.
    func deleteAccount() async {
        guard account != nil, !isDeleting else { return }
        isDeleting = true
        deleteError = nil
        defer { isDeleting = false }
        do {
            if let key = try await keyStore.load() {
                try await service.deleteAccount(accountKey: key)
            }
            try await keyStore.delete()
            submitError = nil
            state = .needsName
        } catch {
            deleteError = "Couldn't delete your account. \(error.localizedDescription)"
        }
    }
}
