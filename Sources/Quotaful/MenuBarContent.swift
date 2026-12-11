// SPDX-License-Identifier: Apache-2.0
import SwiftUI
import QuotafulCore

/// The content rendered into the status item image. The foreground colour is
/// explicit because a rendered bitmap does not adapt on its own.
struct MenuBarContent: View {
    @ObservedObject var store: AppStore
    let dark: Bool

    private var foreground: Color { dark ? .white : .black }
    private var iconSide: CGFloat { 18 }
    private var pieSide: CGFloat { 18 }
    private var fontSize: CGFloat { 14 }

    var body: some View {
        HStack(spacing: 8) {
            switch store.config.displayMode {
            case .focus:
                QuotaPie(
                    fraction: store.focusFraction,
                    innerFraction: nil,
                    colour: QuotaPalette.color(
                        remaining: store.focusRemainingFraction,
                        basis: store.config.displayBasis
                    ),
                    innerColour: .secondary,
                    size: pieSide
                )
                if store.config.showPercentage {
                    Text(verbatim: store.focusFraction.map(L10n.compactPercent) ?? "—")
                        .font(.system(size: fontSize, weight: .medium))
                        .monospacedDigit()
                        .foregroundColor(foreground)
                }
            case .multi:
                multiChips
            }
        }
        .padding(.horizontal, 9)
        .frame(height: 30)
    }

    @ViewBuilder
    private var multiChips: some View {
        let chips = store.chips
        if chips.isEmpty {
            QuotaPie(
                fraction: nil,
                innerFraction: nil,
                colour: .secondary,
                innerColour: .secondary,
                size: pieSide
            )
        } else {
            ForEach(Array(chips.enumerated()), id: \.offset) { _, chip in
                HStack(spacing: 4) {
                    brandMark(chip.kind)
                    QuotaPie(
                        fraction: chip.fraction,
                        innerFraction: store.config.innerGauge ? chip.innerFraction : nil,
                        colour: QuotaPalette.color(
                            remaining: chipRemaining(chip),
                            basis: store.config.displayBasis
                        ),
                        innerColour: QuotaPalette.color(
                            remaining: innerRemaining(chip),
                            basis: store.config.displayBasis
                        ),
                        rims: chip.rimFractions,
                        size: pieSide
                    )
                    if store.config.showPercentage {
                        Text(verbatim: chip.fraction.map(L10n.compactPercent) ?? "!")
                            .font(.system(size: fontSize, weight: .medium))
                            .monospacedDigit()
                            .foregroundColor(chip.fraction == nil ? .orange : foreground)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func brandMark(_ kind: ProviderKind?) -> some View {
        if let kind,
           let icon = BrandIcon.forKind(kind),
           let image = icon.image(template: true) {
            Image(nsImage: image)
                .renderingMode(.template)
                .resizable()
                .interpolation(.high)
                .frame(width: iconSide, height: iconSide)
                .foregroundColor(foreground)
        }
    }

    private func innerRemaining(_ chip: StatusChip) -> Double? {
        guard let fraction = chip.innerFraction else { return nil }
        return store.config.displayBasis == .remaining ? fraction : 1 - fraction
    }

    private func chipRemaining(_ chip: StatusChip) -> Double? {
        guard let fraction = chip.fraction else { return nil }
        return store.config.displayBasis == .remaining ? fraction : 1 - fraction
    }
}
