// SPDX-License-Identifier: Apache-2.0
import SwiftUI
import QuotafulCore

/// One provider in the popover: the mark and name on top, then two columns,
/// "Weekly / 5 h" and "Other limits". The gauge lives in the menu bar item,
/// so the card carries no pie.
struct ProviderCardView: View {
    let state: ProviderState
    let language: Language
    let basis: DisplayBasis

    private var windows: [QuotaWindow] { state.windows }

    private var weekly: QuotaWindow? { state.weeklyWindow }
    private var fiveHour: QuotaWindow? { state.fiveHourWindow }

    /// The weekly window when present, otherwise the first reported window.
    private var primary: QuotaWindow? { weekly ?? windows.first }

    /// Everything that is neither the primary window nor the 5-hour window.
    private var others: [QuotaWindow] {
        state.otherWindows.filter { $0 != primary }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            header
            HStack(alignment: .top, spacing: 14) {
                mainColumn
                    .frame(width: 118, alignment: .leading)
                othersColumn
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(accessibilityText))
    }

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .center, spacing: 10) {
            ProviderMark(
                kind: state.kind,
                symbol: state.symbol,
                size: 24,
                template: false
            )

            VStack(alignment: .leading, spacing: 2) {
                Text(state.displayName)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)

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
            }
            Spacer(minLength: 0)
        }
    }

    // MARK: - Columns

    private var mainColumn: some View {
        VStack(alignment: .leading, spacing: 4) {
            columnTitle("group.main")

            if let window = primary {
                if window.unit == "%" {
                    valueRow(
                        label: weekly == nil
                            ? window.label
                            : L10n.t("group.weekly", language),
                        window: window
                    )
                } else {
                    HStack {
                        Text(window.label)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        Text(verbatim: amountText(window))
                            .font(.caption.monospacedDigit())
                    }
                }
            } else {
                valueRow(label: L10n.t("group.weekly", language), window: nil)
            }

            valueRow(label: L10n.t("group.fiveHour", language), window: fiveHour)
        }
    }

    private var othersColumn: some View {
        VStack(alignment: .leading, spacing: 4) {
            columnTitle("group.others")

            if others.isEmpty {
                Text("—")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(Array(others.enumerated()), id: \.offset) { index, window in
                    HStack(spacing: 5) {
                        // Only the first two windows are drawn as rims on the
                        // menu bar gauge; the dot ties the line to its rim.
                        Circle()
                            .fill(index < 2 ? QuotaPalette.rim(index) : Color.clear)
                            .frame(width: 6, height: 6)
                        Text(window.label)
                            .font(.caption)
                            .lineLimit(1)
                            .truncationMode(.tail)
                        Spacer(minLength: 4)
                        Text(verbatim: percent(window))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(colour(for: window))
                    }
                    .help("\(window.label) — \(percent(window))")
                }
            }
        }
    }

    // MARK: - Building blocks

    private func columnTitle(_ key: String) -> some View {
        Text(L10n.t(key, language))
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
    }

    private func valueRow(label: String, window: QuotaWindow?) -> some View {
        HStack {
            Text(label)
                .font(.caption)
                .lineLimit(1)
            Spacer(minLength: 4)
            if let window {
                Text(verbatim: percent(window))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(colour(for: window))
            } else {
                Text("—")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func colour(for window: QuotaWindow) -> Color {
        QuotaPalette.color(remaining: window.knownFraction(), basis: basis)
    }

    // MARK: - Formatting

    private func percent(_ window: QuotaWindow) -> String {
        guard let fraction = window.fraction(for: basis) else {
            return window.isPendingReset() ? "…" : "—"
        }
        return L10n.compactPercent(fraction)
    }

    private func amountText(_ window: QuotaWindow) -> String {
        let value = basis == .remaining
            ? window.remaining
            : min(window.used, window.limit)
        return "\(Int(value.rounded())) / \(Int(window.limit.rounded())) \(window.unit)"
    }

    private var accessibilityText: String {
        guard let window = primary,
              let fraction = window.fraction(for: basis)
        else {
            return state.failure ?? state.displayName
        }
        let key = basis == .remaining ? "accessibility.chip" : "accessibility.chipUsed"
        return L10n.format(
            key,
            language,
            state.displayName,
            L10n.compactPercent(fraction)
        )
    }
}
