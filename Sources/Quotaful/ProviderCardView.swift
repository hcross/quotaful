// SPDX-License-Identifier: Apache-2.0
import SwiftUI
import QuotafulCore

struct ProviderCardView: View {
    let state: ProviderState
    let language: Language

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: state.symbol)
                Text(state.displayName)
                    .font(.subheadline.weight(.semibold))
                Spacer()
                if let fraction = state.remainingFraction {
                    Text(verbatim: L10n.compactPercent(fraction))
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(QuotaPalette.color(for: fraction))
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
                    QuotaWindowRow(window: window, language: language)
                }
            }
        }
        .padding(10)
        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(accessibilityText))
    }

    private var accessibilityText: String {
        guard let fraction = state.remainingFraction else {
            return state.failure ?? state.displayName
        }
        return L10n.format(
            "accessibility.chip",
            language,
            state.displayName,
            L10n.compactPercent(fraction)
        )
    }
}

struct QuotaWindowRow: View {
    let window: QuotaWindow
    let language: Language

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
            QuotaBar(fraction: window.knownFraction())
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

    private var valueText: String {
        guard let fraction = window.knownFraction() else {
            return window.isPendingReset()
                ? L10n.t("resetPending", language)
                : "—"
        }
        if window.unit == "%" {
            return L10n.format("remaining", language, L10n.compactPercent(fraction))
        }
        return "\(number(window.remaining)) / \(number(window.limit)) \(window.unit)"
    }

    private func number(_ value: Double) -> String {
        value.rounded() == value ? String(Int(value)) : String(format: "%.1f", value)
    }
}

struct QuotaBar: View {
    let fraction: Double?

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.primary.opacity(0.10))
                if let fraction {
                    Capsule()
                        .fill(QuotaPalette.color(for: fraction))
                        .frame(width: max(2, geometry.size.width * fraction))
                }
            }
        }
        .frame(height: 5)
    }
}

enum QuotaPalette {
    static func color(for fraction: Double) -> Color {
        switch fraction {
        case ..<0.10: return .red
        case ..<0.30: return .orange
        case ..<0.60: return .yellow
        default: return .green
        }
    }
}
