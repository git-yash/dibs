//
//  RootView.swift
//  dibs MessagesExtension
//

import SwiftUI
import Messages

/// Picks the screen to show for the current presentation style and account state.
struct RootView: View {
    let model: ExtensionModel

    var body: some View {
        switch model.presentationStyle {
        case .transcript:
            // Shown inside the conversation bubble when using MSMessageLiveLayout.
            TranscriptView(model: model)
        case .expanded:
            switch model.account.state {
            case .ready(let account):
                ExpandedView(model: model, account: account)
            case .needsName:
                NameEntryView(model: model)
            case .loading:
                ProgressView()
            case .failed(let message):
                AccountErrorView(model: model, message: message)
            }
        default:
            if model.account.account != nil {
                CompactView(model: model)
            } else {
                WelcomeCompactView(model: model)
            }
        }
    }
}
