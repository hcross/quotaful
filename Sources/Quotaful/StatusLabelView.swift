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
            // MenuBarExtra does not reliably expand ForEach in a status item
            // label, so the chips are composed explicitly.
            HStack(spacing: 6) {
                chipView(chips, 0)
                if chips.count > 1 { chipView(chips, 1) }
                if chips.count > 2 { chipView(chips, 2) }
                if chips.count > 3 { chipView(chips, 3) }
                if chips.count > 4 {
                    Text(verbatim: "+\(chips.count - 4)").font(.caption2)
                }
            }
            .help("multi · \(chips.count) emplacement(s)")
        }
    }

    @ViewBuilder
    private func chipView(_ chips: [StatusChip], _ index: Int) -> some View {
        let chip = chips[index]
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
                Text(verbatim: L10n.compactPercent(fraction))
                    .monospacedDigit()
            } else {
                Text(verbatim: "!")
                    .foregroundStyle(.orange)
            }
        }
        .help(chip.failure.map { "\(chip.name): \($0)" } ?? chip.name)
        .accessibilityLabel(Text(chipAccessibility(chip)))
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
