// SPDX-License-Identifier: Apache-2.0
import Foundation

/// The single aggregation rule of the application.
///
/// The focus value is the arithmetic mean of the remaining fractions: one
/// window, one voice. Unknown fractions are excluded from both the sum and the
/// count, never counted as zero.
public enum QuotaAggregation {
    public static func meanFraction(
        of windows: [QuotaWindow],
        at now: Date = Date()
    ) -> Double? {
        let fractions = windows.compactMap { $0.knownFraction(at: now) }
        guard !fractions.isEmpty else { return nil }
        return fractions.reduce(0, +) / Double(fractions.count)
    }

    public static func meanFraction(
        ofProviders providers: [ProviderSnapshot],
        at now: Date = Date()
    ) -> Double? {
        meanFraction(of: providers.flatMap(\.windows), at: now)
    }

    /// Mean over the same known windows, for the selected display basis.
    public static func meanFraction(
        of windows: [QuotaWindow],
        basis: DisplayBasis,
        at now: Date = Date()
    ) -> Double? {
        let fractions = windows.compactMap { $0.fraction(for: basis, at: now) }
        guard !fractions.isEmpty else { return nil }
        return fractions.reduce(0, +) / Double(fractions.count)
    }

    public static func meanFraction(
        ofProviders providers: [ProviderSnapshot],
        basis: DisplayBasis,
        at now: Date = Date()
    ) -> Double? {
        meanFraction(of: providers.flatMap(\.windows), basis: basis, at: now)
    }

    /// The "most comfortable" rule: highest remaining, or lowest used.
    public static func focusFraction(
        of windows: [QuotaWindow],
        basis: DisplayBasis,
        at now: Date = Date()
    ) -> Double? {
        let fractions = windows.compactMap { $0.fraction(for: basis, at: now) }
        guard !fractions.isEmpty else { return nil }
        return basis == .remaining ? fractions.max() : fractions.min()
    }
}
