// SPDX-License-Identifier: Apache-2.0
import SwiftUI
import QuotafulCore

struct ProviderCardView: View {
    let state: ProviderState
    let language: Language
    let basis: DisplayBasis
    let showInner: Bool

    private var windows: [QuotaWindow] { state.windows }

    private var weekly: QuotaWindow? { state.weeklyWindow }
    private var fiveHour: QuotaWindow? { state.fiveHourWindow }

    /// The weekly window when present, otherwise the first reported window.
    private var primary: QuotaWindow? { weekly ?? windows.first }

    private var others: [QuotaWindow] { state.otherWindows }

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            ProviderMark(
                kind: state.kind,
                symbol: state.symbol,
                size: 24,
                template: false
            )

            VStack(alignment: .leading, spacing: 2) {
                Text(state.displayName)
                    .font(.subheadline.weight(.semibold))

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

            Spacer(minLength: 8)

            weeklyGroup
            fiveHourGroup
            othersGroup
        }
        .padding(10)
        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(accessibilityText))
    }

    // MARK: - Groups

    private var weeklyGroup: some View {
        VStack(spacing: 3) {
            Text(L10n.t("group.weekly", language))
                .font(.caption2)
                .foregroundStyle(.secondary)

            if let window = primary, window.unit == "%" {
                QuotaPie(
                    fraction: window.fraction(for: basis),
                    innerFraction: showInner ? fiveHour?.fraction(for: basis) : nil,
                    colour: QuotaPalette.color(
                        remaining: window.knownFraction(),
                        basis: basis
                    ),
                    innerColour: QuotaPalette.color(
                        remaining: fiveHour?.knownFraction(),
                        basis: basis
                    ),
                    rims: others.prefix(2).compactMap { $0.fraction(for: basis) },
                    size: 34
                )
                Text(verbatim: percent(window))
                    .font(.caption.monospacedDigit())
            } else if let window = primary {
                Text(verbatim: amountText(window))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            } else {
                Text("—")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: 56)
    }

    private var fiveHourGroup: some View {
        VStack(spacing: 3) {
            Text(L10n.t("group.fiveHour", language))
                .font(.caption2)
                .foregroundStyle(.secondary)

            if let window = fiveHour {
                Text(verbatim: percent(window))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(
                        QuotaPalette.color(
                            remaining: window.knownFraction(),
                            basis: basis
                        )
                    )
            } else {
                Text("—")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: 44)
    }

    private var othersGroup: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(L10n.t("group.others", language))
                .font(.caption2)
                .foregroundStyle(.secondary)

            if others.isEmpty {
                Text("—")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(Array(others.prefix(2).enumerated()), id: \.offset) { index, window in
                    HStack(spacing: 3) {
                        Circle()
                            .fill(QuotaPalette.rim(index))
                            .frame(width: 5, height: 5)
                        Text(window.label)
                            .font(.caption2)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer(minLength: 2)
                        Text(verbatim: percent(window))
                            .font(.caption2.monospacedDigit())
                    }
                    .help("\(window.label) — \(percent(window))")
                }
            }
        }
        .frame(width: 54, alignment: .leading)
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
