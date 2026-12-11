// SPDX-License-Identifier: Apache-2.0
import SwiftUI

@main
struct QuotafulApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        Settings { EmptyView() }
    }
}
