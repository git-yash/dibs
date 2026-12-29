//
//  AccountErrorView.swift
//  dibs MessagesExtension
//

import SwiftUI

struct AccountErrorView: View {
    let model: ExtensionModel
    let message: String

    var body: some View {
        ContentUnavailableView {
            Label("Couldn't load your account", systemImage: "exclamationmark.triangle")
        } description: {
            Text(message)
        } actions: {
            Button("Try again") {
                Task { await model.account.refresh() }
            }
            .buttonStyle(.borderedProminent)
        }
    }
}
