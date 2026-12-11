// SPDX-License-Identifier: Apache-2.0
import SwiftUI
import QuotafulCore

struct StatusLabelView: View {
    @ObservedObject var store: AppStore

    var body: some View {
        switch store.config.displayMode {
        case .focus:
            focusLabel
        case .text:
            textLabel
        case .multi:
            multiLabel
        }
    }

    private var focusLabel: some View {
        HStack(spacing: 4) {
            Image(systemName: "gauge.with.dots.needle.bottom.50percent")
            if let fraction = store.focusFraction {
                Text(verbatim: L10n.compactPercent(fraction)).monospacedDigit()
            }
        }
        .accessibilityLabel(Text(accessibilityText))
    }

    private var textLabel: some View {
        HStack(spacing: 4) {
            Image(systemName: "gauge.with.dots.needle.bottom.50percent")
            if let fraction = store.focusFraction {
                Text(verbatim: "\(L10n.compactPercent(fraction)) \(leftSuffix)")
                    .monospacedDigit()
            }
        }
        .accessibilityLabel(Text(accessibilityText))
    }

    @ViewBuilder
    private var multiLabel: some View {
        let chips = store.chips
        if chips.isEmpty {
            Image(systemName: "gauge.with.dots.needle.bottom.50percent")
                .accessibilityLabel(Text(L10n.t("accessibility.noData", store.language)))
        } else {
            HStack(spacing: 6) {
                ForEach(chips) { chip in
                    HStack(spacing: 2) {
                        ProviderMark(
                            kind: chip.kind,
                            symbol: chip.symbol,
                            size: 12,
                            template: true
                        )
                        if let fraction = chip.fraction {
                            Text(verbatim: L10n.compactPercent(fraction)).monospacedDigit()
                        } else {
                            Text(verbatim: "—")
                        }
                    }
                    .help(chip.name)
                    .accessibilityLabel(Text(chipAccessibility(chip)))
                }
            }
        }
    }

    private var leftSuffix: String {
        switch store.config.displayBasis {
        case .remaining:
            return store.language == .fr ? "restants" : "left"
        case .used:
            return store.language == .fr ? "utilisés" : "used"
        }
    }

    private var accessibilityText: String {
        guard let fraction = store.focusFraction else {
            return L10n.t("accessibility.noData", store.language)
        }
        let key = store.config.displayBasis == .remaining
            ? "accessibility.focus"
            : "accessibility.focusUsed"
        return L10n.format(key, store.language, L10n.compactPercent(fraction))
    }

    private func chipAccessibility(_ chip: StatusChip) -> String {
        guard let fraction = chip.fraction else {
            return L10n.format("accessibility.unknown", store.language, chip.name)
        }
        let key = store.config.displayBasis == .remaining
            ? "accessibility.chip"
            : "accessibility.chipUsed"
        return L10n.format(key, store.language, chip.name, L10n.compactPercent(fraction))
    }
}
