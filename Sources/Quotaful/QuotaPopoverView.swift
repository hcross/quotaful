// SPDX-License-Identifier: Apache-2.0
import SwiftUI
import AppKit
import QuotafulCore

struct QuotaPopoverView: View {
    @ObservedObject var store: AppStore
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            notices
            content
            Divider()
            footer
        }
        .padding(14)
        .frame(width: 360)
    }

    // MARK: - Sections

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: "Quotaful").font(.headline)
                Text(L10n.t("tagline", store.language))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button {
                Task { await store.refresh() }
            } label: {
                Image(systemName: "arrow.clockwise")
            }
            .buttonStyle(.borderless)
            .disabled(store.isRefreshing)
            .help(L10n.t("refresh", store.language))
        }
    }

    @ViewBuilder
    private var notices: some View {
        if let error = store.configError {
            notice(text: error, colour: .red)
        }
    }

    @ViewBuilder
    private var content: some View {
        if !store.hasAnyProvider {
            Text(L10n.t("noProviders", store.language))
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            VStack(spacing: 10) {
                ForEach(store.states) { state in
                    ProviderCardView(
                        state: state,
                        language: store.language,
                        basis: store.config.displayBasis,
                        showInner: store.config.innerGauge
                    )
                }
            }
        }
    }

    private var footer: some View {
        HStack(spacing: 10) {
            if let lastRefresh = store.lastRefresh {
                Text(
                    L10n.format(
                        "updated",
                        store.language,
                        lastRefresh.formatted(date: .omitted, time: .shortened)
                    )
                )
                .font(.caption2)
                .foregroundStyle(.secondary)
            } else {
                Text(L10n.t("neverUpdated", store.language))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button(L10n.t("config", store.language)) {
                openWindow(id: "settings")
                NSApp.activate(ignoringOtherApps: true)
            }
            .buttonStyle(.borderless)
            Button(L10n.t("reload", store.language)) { store.reloadConfig() }
                .buttonStyle(.borderless)
            Button(L10n.t("quit", store.language)) { store.quit() }
                .buttonStyle(.borderless)
        }
    }

    private func notice(text: String, colour: Color) -> some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(colour)
            .fixedSize(horizontal: false, vertical: true)
    }
}
