//
//  MessagesViewController.swift
//  dibs MessagesExtension
//
//  Created by Yash Shah on 12/28/26.
//

import UIKit
import Messages
import SwiftUI

/// Thin UIKit layer required by the Messages framework. It forwards conversation
/// and presentation events into `ExtensionModel` and hosts the SwiftUI `RootView`.
class MessagesViewController: MSMessagesAppViewController {

    private let model = ExtensionModel()

    override func viewDidLoad() {
        super.viewDidLoad()

        model.requestPresentationStyle = { [weak self] style in
            self?.requestPresentationStyle(style)
        }

        let hosting = UIHostingController(rootView: RootView(model: model))
        hosting.view.backgroundColor = .clear
        addChild(hosting)
        hosting.view.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(hosting.view)
        NSLayoutConstraint.activate([
            hosting.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            hosting.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            hosting.view.topAnchor.constraint(equalTo: view.topAnchor),
            hosting.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        hosting.didMove(toParent: self)
    }

    // MARK: - Conversation Handling

    override func willBecomeActive(with conversation: MSConversation) {
        model.presentationStyle = presentationStyle
        model.update(from: conversation)

        Task {
            await model.account.refresh()
            // First run: the name field needs the keyboard, which compact mode doesn't offer.
            if model.account.state == .needsName, presentationStyle == .compact {
                requestPresentationStyle(.expanded)
            }
        }
    }

    override func didResignActive(with conversation: MSConversation) {
        // Save any state needed to restore the extension if it is terminated.
    }

    override func didReceive(_ message: MSMessage, conversation: MSConversation) {
        // A message from another instance of this extension arrived.
        model.update(from: conversation)
    }

    override func didStartSending(_ message: MSMessage, conversation: MSConversation) {
        // Called when the user taps the send button.
    }

    override func didCancelSending(_ message: MSMessage, conversation: MSConversation) {
        // Called when the user deletes the message without sending it.
    }

    override func didSelect(_ message: MSMessage, conversation: MSConversation) {
        model.update(from: conversation)
    }

    override func willTransition(to presentationStyle: MSMessagesAppPresentationStyle) {
        model.isPresentationSettled = false
        model.presentationStyle = presentationStyle
    }

    override func didTransition(to presentationStyle: MSMessagesAppPresentationStyle) {
        model.presentationStyle = presentationStyle
        model.isPresentationSettled = true
    }
}
