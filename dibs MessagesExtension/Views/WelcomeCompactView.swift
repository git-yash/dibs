//
//  WelcomeCompactView.swift
//  dibs MessagesExtension
//

import SwiftUI

/// Compact drawer before the user has a name. The controller usually expands straight to
/// `NameEntryView`; this covers the moment before that, or a user who collapses it.
struct WelcomeCompactView: View {
    let model: ExtensionModel

    var body: some View {
        VStack(spacing: 12) {
            if model.account.state == .loading {
                ProgressView()
            } else {
                Text("Plan dinner with your group")
                    .font(.headline)
                Button("Get started") {
                    model.expand()
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
