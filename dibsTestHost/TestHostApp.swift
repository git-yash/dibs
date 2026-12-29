//
//  TestHostApp.swift
//  dibsTestHost
//
//  Empty app that only exists to host dibsTests. The real container app is
//  iMessage-only and can't host tests, and tests without a host get no Keychain
//  entitlement (-34018). This app has the same Keychain Sharing group as dibs.
//

import SwiftUI

@main
struct TestHostApp: App {
    var body: some Scene {
        WindowGroup {
            Text("dibs test host")
        }
    }
}
