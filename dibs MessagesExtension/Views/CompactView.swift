//
//  CompactView.swift
//  dibs MessagesExtension
//

import SwiftUI

/// Placeholder for the compact drawer: quick Send and filter chips.
struct CompactView: View {
    let model: ExtensionModel

    var body: some View {
        VStack(spacing: 12) {
            Text("Where should we eat?")
                .font(.headline)
            Button("Start a plan") {
                model.expand()
            }
            .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

#Preview {
    CompactView(model: ExtensionModel())
}
