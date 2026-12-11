// SPDX-License-Identifier: Apache-2.0
import SwiftUI
import QuotafulCore

struct ProviderCardView: View {
    let state: ProviderState
    let language: Language
    let basis: DisplayBasis

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                ProviderMark(
                    kind: state.kind,
                    symbol: state.symbol,
                    size: 16,
                    template: false
                )
                Text(state.displayName)
                    .font(.subheadline.weight(.semibold))
                Spacer()
                if let display = state.meanFraction(basis: basis) {
                    Text(verbatim: L10n.compactPercent(display))
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(colour(forRemaining: state.remainingFraction))
                }
            }

            if let failure = state.failure {
                Text(failure)
                    .font(.caption2)
                    .foregroundStyle(state.snapshot == nil ? Color.secondary : Color.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if state.isStale, let producedAt = state.snapshot?.producedAt {
                Text(
                    L10n.format(
                        "stale",
                        language,
                        producedAt.formatted(date: .omitted, time: .shortened)
                    )
                )
                .font(.caption2)
                .foregroundStyle(.orange)
            }

            if state.windows.isEmpty {
                Text(L10n.t("noProviders", language))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(state.windows) { window in
                    QuotaWindowRow(window: window, language: language, basis: basis)
                }
            }
        }
        .padding(10)
        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(accessibilityText))
    }

    private func colour(forRemaining remaining: Double?) -> Color {
        guard let remaining else { return .secondary }
        return QuotaPalette.color(forRemaining: remaining)
    }

    private var accessibilityText: String {
        guard let display = state.meanFraction(basis: basis) else {
            return state.failure ?? state.displayName
        }
        let key = basis == .remaining ? "accessibility.chip" : "accessibility.chipUsed"
        return L10n.format(
            key,
            language,
            state.displayName,
            L10n.compactPercent(display)
        )
    }
}

struct QuotaWindowRow: View {
    let window: QuotaWindow
    let language: Language
    let basis: DisplayBasis

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 6) {
                Text(window.label)
                    .font(.caption)
                Spacer()
                Text(verbatim: valueText)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            QuotaBar(fraction: displayFraction, colour: barColour)
            if let resetsAt = window.resetsAt, !window.isPendingReset() {
                Text(
                    L10n.format(
                        "windowReset",
                        language,
                        resetsAt.formatted(date: .omitted, time: .shortened)
                    )
                )
                .font(.caption2)
                .foregroundStyle(.tertiary)
            }
        }
    }

    private var displayFraction: Double? {
        window.fraction(for: basis)
    }

    /// Colour is always keyed to the remaining fraction, never to the basis.
    private var barColour: Color {
        guard let remaining = window.knownFraction() else { return .secondary }
        return QuotaPalette.color(forRemaining: remaining)
    }

    private var valueText: String {
        guard let display = displayFraction else {
            return window.isPendingReset()
                ? L10n.t("resetPending", language)
                : "—"
        }
        if window.unit == "%" {
            let key = basis == .remaining ? "remaining" : "used"
            return L10n.format(key, language, L10n.compactPercent(display))
        }
        let amount = basis == .remaining
            ? window.remaining
            : min(window.used, window.limit)
        return "\(number(amount)) / \(number(window.limit)) \(window.unit)"
    }

    private func number(_ value: Double) -> String {
        value.rounded() == value ? String(Int(value)) : String(format: "%.1f", value)
    }
}

struct QuotaBar: View {
    let fraction: Double?
    let colour: Color

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.primary.opacity(0.10))
                if let fraction {
                    Capsule()
                        .fill(colour)
                        .frame(width: max(2, geometry.size.width * fraction))
                }
            }
        }
        .frame(height: 5)
    }
}

enum QuotaPalette {
    /// Danger is always expressed on the remaining fraction.
    static func color(forRemaining fraction: Double) -> Color {
        switch fraction {
        case ..<0.10: return .red
        case ..<0.30: return .orange
        case ..<0.60: return .yellow
        default: return .green
        }
    }
}
