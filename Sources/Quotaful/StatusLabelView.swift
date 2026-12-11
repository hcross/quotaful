// SPDX-License-Identifier: Apache-2.0
import SwiftUI
import QuotafulCore

struct StatusLabelView: View {
    @ObservedObject var store: AppStore

    var body: some View {
        switch store.config.displayMode {
        case .focus:
            focusLabel
        case .multi:
            multiLabel
        }
    }

    // MenuBarExtra renders one Text reliably; anything richer is dropped.
    private var focusLabel: some View {
        Text(verbatim: store.focusFraction.map(L10n.compactPercent) ?? "—")
            .monospacedDigit()
            .help("focus")
            .accessibilityLabel(Text(accessibilityText))
    }

    private var multiLabel: some View {
        Text(verbatim: multiText)
            .monospacedDigit()
            .help("multi · \(store.chips.count) emplacement(s)")
            .accessibilityLabel(Text(accessibilityText))
    }

    private var multiText: String {
        let chips = store.chips
        guard !chips.isEmpty else { return "—" }
        return chips
            .map { $0.fraction.map(L10n.compactPercent) ?? "!" }
            .joined(separator: " · ")
    }

    private var accessibilityText: String {
        if store.config.displayMode == .multi {
            return "Quotaful " + multiText
        }
        guard let fraction = store.focusFraction else {
            return L10n.t("accessibility.noData", store.language)
        }
        let key = store.config.displayBasis == .remaining
            ? "accessibility.focus"
            : "accessibility.focusUsed"
        return L10n.format(key, store.language, L10n.compactPercent(fraction))
    }
}
