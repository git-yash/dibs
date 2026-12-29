//
//  NameEntryView.swift
//  dibs MessagesExtension
//

import SwiftUI

/// First-run screen: the only thing a new user ever types.
/// Shown in expanded mode because compact mode has no keyboard.
struct NameEntryView: View {
    let model: ExtensionModel

    @State private var name = ""
    @State private var showingReturningHelp = false
    @State private var isCheckingAgain = false
    @FocusState private var nameFieldFocused: Bool

    private var account: AccountModel { model.account }
    private var canSubmit: Bool { !AccountModel.cleaned(name).isEmpty && !account.isSubmitting }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("What should friends call you?")
                        .font(.largeTitle.bold())
                    Text("Your group sees this name when you vote. No account or password needed.")
                        .foregroundStyle(.secondary)
                }

                TextField("Your name", text: $name)
                    // Lets QuickType suggest the name from the user's own contact card.
                    .textContentType(.givenName)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .focused($nameFieldFocused)
                    .onSubmit(submit)
                    .onChange(of: name) { _, newValue in
                        if newValue.count > AccountModel.maxNameLength {
                            name = String(newValue.prefix(AccountModel.maxNameLength))
                        }
                    }
                    .padding()
                    .background(.fill.tertiary, in: .rect(cornerRadius: 12))

                if let error = account.submitError {
                    Label(error, systemImage: "exclamationmark.triangle")
                        .font(.footnote)
                        .foregroundStyle(.red)
                }

                Button(action: submit) {
                    Group {
                        if account.isSubmitting {
                            ProgressView()
                        } else {
                            Text("Continue")
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(!canSubmit)

                returningUserSection
            }
            .padding(24)
        }
        .scrollDismissesKeyboard(.interactively)
        // Focus only once the expand animation has finished.
        .task(id: model.isPresentationSettled) {
            if model.isPresentationSettled {
                nameFieldFocused = true
            }
        }
    }

    @ViewBuilder
    private var returningUserSection: some View {
        if showingReturningHelp {
            VStack(alignment: .leading, spacing: 12) {
                Text("Used dibs on another device?")
                    .font(.headline)
                Text("If iCloud Keychain is on, this device picks up your name automatically. It can take a few minutes to sync. Otherwise, enter the same name and you can link your accounts later.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Button {
                    Task {
                        isCheckingAgain = true
                        await account.refresh()
                        isCheckingAgain = false
                    }
                } label: {
                    if isCheckingAgain {
                        ProgressView()
                    } else {
                        Text("Check again")
                    }
                }
                .disabled(isCheckingAgain)
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.fill.quaternary, in: .rect(cornerRadius: 12))
        } else {
            Button("Used dibs before?") {
                withAnimation { showingReturningHelp = true }
            }
            .font(.subheadline)
            .frame(maxWidth: .infinity)
        }
    }

    private func submit() {
        guard canSubmit else { return }
        Task { await account.createAccount(displayName: name) }
    }
}

#Preview {
    NameEntryView(model: ExtensionModel())
}
