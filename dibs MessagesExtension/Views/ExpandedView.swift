//
//  ExpandedView.swift
//  dibs MessagesExtension
//

import SwiftUI
import Messages

/// Placeholder for the expanded view: filters, voting, time picking, details.
struct ExpandedView: View {
    let model: ExtensionModel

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
            }
            .navigationTitle("New plan")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { model.collapse() }
                }
            }
        }
    }
}

#Preview {
    ExpandedView(model: ExtensionModel())
}
