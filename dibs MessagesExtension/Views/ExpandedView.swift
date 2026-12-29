//
//  ExpandedView.swift
//  dibs MessagesExtension
//

import SwiftUI
import Messages

/// Placeholder for the expanded view: filters, voting, time picking, details.
struct ExpandedView: View {
    let model: ExtensionModel
    let account: Account

    @State private var confirmingDelete = false

    var body: some View {
        NavigationStack {
            List {
                Section("Filters") {
                    Text("Cuisine, price, distance…")
                        .foregroundStyle(.secondary)
                }
                if let url = model.selectedMessage?.url {
                    Section("Opened from message") {
                        Text(url.absoluteString)
                            .font(.caption.monospaced())
                    }
                }
                Section {
                    Button(role: .destructive) {
                        confirmingDelete = true
                    } label: {
                        HStack {
                            Text(model.account.isDeleting ? "Deleting…" : "Delete account")
                            if model.account.isDeleting {
                                Spacer()
                                ProgressView()
                            }
                        }
                    }
                    .disabled(model.account.isDeleting)
                    .confirmationDialog("Delete your account?", isPresented: $confirmingDelete,
                                        titleVisibility: .visible) {
                        Button("Delete account", role: .destructive) {
                            Task { await model.account.deleteAccount() }
                        }
                    } message: {
                        Text("Your name, votes and ratings will be removed on all your devices. This can't be undone.")
                    }
                } footer: {
                    if let error = model.account.deleteError {
                        Text(error).foregroundStyle(.red)
                    } else {
                        Text("Removes your name and data. You'll be asked for a name again.")
                    }
                }
            }
            .navigationTitle("Hi, \(account.displayName)")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { model.collapse() }
                }
            }
        }
    }
}

#Preview {
    ExpandedView(model: ExtensionModel(), account: Account(id: UUID(), displayName: "Priya"))
}
