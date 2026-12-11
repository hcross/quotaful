// SPDX-License-Identifier: Apache-2.0
import Foundation

/// A single quota allowance with its own meaning, unit and reset instant.
public struct QuotaWindow: Identifiable, Codable, Sendable, Hashable {
    public var id: String
    public var label: String
    public var used: Double
    public var limit: Double
    public var unit: String
    public var resetsAt: Date?
    /// Configuration-only override used by threshold resolution.
    /// The domain never interprets it.
    public var alertThreshold: Double?

    public init(
        id: String,
        label: String,
        used: Double,
        limit: Double,
        unit: String,
        resetsAt: Date? = nil,
        alertThreshold: Double? = nil
    ) {
        self.id = id
        self.label = label
        self.used = used
        self.limit = limit
        self.unit = unit
        self.resetsAt = resetsAt
        self.alertThreshold = alertThreshold
    }

    /// `max(0, limit - used)`, never negative.
    public var remaining: Double {
        max(0, limit - used)
    }

    /// `remaining / limit` when the limit is strictly positive, otherwise unknown.
    public var remainingFraction: Double? {
        guard limit > 0 else { return nil }
        return min(1, max(0, remaining / limit))
    }

    /// A window whose reset instant has passed carries no usable fraction until
    /// the provider reports a fresh sample.
    public func isPendingReset(at now: Date = Date()) -> Bool {
        guard let resetsAt else { return false }
        return resetsAt <= now
    }

    /// The fraction the UI and the aggregation may use.
    public func knownFraction(at now: Date = Date()) -> Double? {
        guard !isPendingReset(at: now) else { return nil }
        return remainingFraction
    }

    /// `used / limit` when the limit is strictly positive, otherwise unknown.
    public var usedFraction: Double? {
        guard limit > 0 else { return nil }
        return min(1, max(0, used / limit))
    }

    public func knownUsedFraction(at now: Date = Date()) -> Double? {
        guard !isPendingReset(at: now) else { return nil }
        return usedFraction
    }

    /// The fraction for the selected display basis.
    public func fraction(for basis: DisplayBasis, at now: Date = Date()) -> Double? {
        switch basis {
        case .remaining: return knownFraction(at: now)
        case .used: return knownUsedFraction(at: now)
        }
    }
}
