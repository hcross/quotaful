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
            focusPie
            if let fraction = store.focusFraction {
                Text(verbatim: L10n.compactPercent(fraction)).monospacedDigit()
            }
        }
        .accessibilityLabel(Text(accessibilityText))
    }

    private var focusPie: some View {
        QuotaPie(
            fraction: store.focusFraction,
            innerFraction: nil,
            colour: QuotaPalette.color(
                remaining: store.focusRemainingFraction,
                basis: store.config.displayBasis
            ),
            innerColour: .secondary,
            size: 14
        )
    }

    private var textLabel: some View {
        HStack(spacing: 4) {
            focusPie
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
            QuotaPie(
                fraction: nil,
                innerFraction: nil,
                colour: .secondary,
                innerColour: .secondary,
                size: 14
            )
            .accessibilityLabel(Text(L10n.t("accessibility.noData", store.language)))
        } else {
            HStack(spacing: 6) {
                ForEach(chips) { chip in
                    HStack(spacing: 2) {
                        QuotaPie(
                            fraction: chip.fraction,
                            innerFraction: nil,
                            colour: QuotaPalette.color(
                                remaining: chipRemaining(chip),
                                basis: store.config.displayBasis
                            ),
                            innerColour: .secondary,
                            size: 11
                        )
                        if let fraction = chip.fraction {
                            Text(verbatim: L10n.compactPercent(fraction)).monospacedDigit()
                        } else {
                            Text(verbatim: "!")
                                .foregroundStyle(.orange)
                        }
                    }
                    .help(chip.failure.map { "\(chip.name): \($0)" } ?? chip.name)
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

    private func chipRemaining(_ chip: StatusChip) -> Double? {
        guard let fraction = chip.fraction else { return nil }
        return store.config.displayBasis == .remaining ? fraction : 1 - fraction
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
