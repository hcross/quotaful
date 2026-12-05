// SPDX-License-Identifier: Apache-2.0
import SwiftUI
import AppKit
import QuotafulCore

@main
@MainActor
struct QuotafulApp: App {
    @StateObject private var store = AppStore()

    init() {
        NSApplication.shared.setActivationPolicy(.accessory)
    }

    var body: some Scene {
        MenuBarExtra {
            VStack(alignment: .leading, spacing: 10) {
                Text("Quotaful").font(.headline)
                Text("Never run empty.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Divider()
                Text(store.summary)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Divider()
                HStack {
                    Spacer()
                    Button("Quit") { NSApplication.shared.terminate(nil) }
                }
            }
            .padding(14)
            .frame(width: 320)
        } label: {
            Image(systemName: "gauge.with.dots.needle.bottom.50percent")
        }
        .menuBarExtraStyle(.window)
    }
}

@MainActor
final class AppStore: ObservableObject {
    @Published private(set) var summary: String

    init() {
        do {
            let config = try ConfigStore.loadOrCreate()
            let enabled = config.providers.filter(\.enabled).count
            summary = "\(enabled) provider(s) configured · mode \(config.displayMode.rawValue) · refresh \(config.refreshIntervalSeconds)s"
        } catch {
            summary = "Configuration error: \(ConfigError.wrapping(error).errorDescription ?? "unknown")"
        }
    }
}
