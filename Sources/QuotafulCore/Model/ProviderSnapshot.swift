// SPDX-License-Identifier: Apache-2.0
import Foundation

/// The state of one provider at one instant.
///
/// The invariant is enforced by the factories: a snapshot carries either at
/// least one window or exactly one unavailability reason, never both.
public struct ProviderSnapshot: Identifiable, Sendable, Equatable {
    public let id: String
    public let displayName: String
    public let symbol: String
    public let windows: [QuotaWindow]
    public let unavailableReason: String?
    public let producedAt: Date

    private init(
        id: String,
        displayName: String,
        symbol: String,
        windows: [QuotaWindow],
        unavailableReason: String?,
        producedAt: Date
    ) {
        self.id = id
        self.displayName = displayName
        self.symbol = symbol
        self.windows = windows
        self.unavailableReason = unavailableReason
        self.producedAt = producedAt
    }

    public static func available(
        id: String,
        displayName: String,
        symbol: String,
        windows: [QuotaWindow],
        producedAt: Date = Date()
    ) -> ProviderSnapshot {
        guard !windows.isEmpty else {
            return unavailable(
                id: id,
                displayName: displayName,
                symbol: symbol,
                reason: "No quota window was reported.",
                producedAt: producedAt
            )
        }
        return ProviderSnapshot(
            id: id,
            displayName: displayName,
            symbol: symbol,
            windows: windows,
            unavailableReason: nil,
            producedAt: producedAt
        )
    }

    public static func unavailable(
        id: String,
        displayName: String,
        symbol: String,
        reason: String,
        producedAt: Date = Date()
    ) -> ProviderSnapshot {
        ProviderSnapshot(
            id: id,
            displayName: displayName,
            symbol: symbol,
            windows: [],
            unavailableReason: reason,
            producedAt: producedAt
        )
    }

    public var isAvailable: Bool { unavailableReason == nil }

    /// Mean of the provider's own known fractions.
    public func meanFraction(at now: Date = Date()) -> Double? {
        QuotaAggregation.meanFraction(of: windows, at: now)
    }
}
