//
//  TranscriptView.swift
//  dibs MessagesExtension
//

import SwiftUI

/// Placeholder for the interactive bubble drawn in the conversation (MSMessageLiveLayout).
/// When this is wired up, override `contentSizeThatFits(_:)` in MessagesViewController
/// to tell Messages how big the bubble is.
struct TranscriptView: View {
    let model: ExtensionModel

    var body: some View {
        Text("Dinner plan")
            .font(.headline)
            .padding()
    }
}
