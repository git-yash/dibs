//
//  RootView.swift
//  dibs MessagesExtension
//

import SwiftUI
import Messages

/// Picks the screen to show for the current presentation style.
struct RootView: View {
    let model: ExtensionModel

    var body: some View {
        switch model.presentationStyle {
        case .expanded:
            ExpandedView(model: model)
        case .transcript:
            // Shown inside the conversation bubble when using MSMessageLiveLayout.
            TranscriptView(model: model)
        default:
            CompactView(model: model)
        }
    }
}
