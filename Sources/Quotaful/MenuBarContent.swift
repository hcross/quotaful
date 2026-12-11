// SPDX-License-Identifier: Apache-2.0
import SwiftUI
import QuotafulCore

/// The content rendered into the status item image. Full SwiftUI composition is
/// allowed here because it becomes a bitmap, not a MenuBarExtra label.
struct MenuBarContent: View {
    @ObservedObject var store: AppStore

    var body: some View {
        HStack(spacing: 6) {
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
                    size: 15
                )
                Text(verbatim: store.focusFraction.map(L10n.compactPercent) ?? "—")
                    .font(.system(size: 12))
                    .monospacedDigit()
            case .multi:
                multiChips
            }
        }
        .padding(.horizontal, 6)
        .frame(height: 22)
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
                size: 14
            )
        } else {
            ForEach(Array(chips.enumerated()), id: \.offset) { _, chip in
                HStack(spacing: 3) {
                    if let kind = chip.kind,
                       let icon = BrandIcon.forKind(kind),
                       let image = icon.image(template: false) {
                        Image(nsImage: image)
                            .resizable()
                            .interpolation(.high)
                            .frame(width: 12, height: 12)
                    }
                    QuotaPie(
                        fraction: chip.fraction,
                        innerFraction: nil,
                        colour: QuotaPalette.color(
                            remaining: chipRemaining(chip),
                            basis: store.config.displayBasis
                        ),
                        innerColour: .secondary,
                        size: 12
                    )
                    Text(verbatim: chip.fraction.map(L10n.compactPercent) ?? "!")
                        .font(.system(size: 12))
                        .monospacedDigit()
                }
            }
        }
    }

    private func chipRemaining(_ chip: StatusChip) -> Double? {
        guard let fraction = chip.fraction else { return nil }
        return store.config.displayBasis == .remaining ? fraction : 1 - fraction
    }
}
