//
//  ExtensionModel.swift
//  dibs MessagesExtension
//

import Messages
import Observation

/// State shared between `MessagesViewController` and the SwiftUI views.
/// The controller writes to it from Messages callbacks; views read from it.
@MainActor
@Observable
final class ExtensionModel {
    var presentationStyle: MSMessagesAppPresentationStyle = .compact

    /// False between `willTransition` and `didTransition`. Focus text fields only once this is
    /// true again: calling `becomeFirstResponder` mid-transition can crash the extension.
    var isPresentationSettled = true

    let account = AccountModel()

    /// The message the user tapped to open the extension, if any.
    /// Its URL carries the shared state (group_id, session_id, ...).
    var selectedMessage: MSMessage?

    /// Set by the controller so views can ask to switch between compact and expanded.
    @ObservationIgnored
    var requestPresentationStyle: (MSMessagesAppPresentationStyle) -> Void = { _ in }

    func update(from conversation: MSConversation) {
        selectedMessage = conversation.selectedMessage
    }

    func expand() {
        requestPresentationStyle(.expanded)
    }

    func collapse() {
        requestPresentationStyle(.compact)
    }
}
