// SPDX-License-Identifier: Apache-2.0
import Foundation

/// Serialises calls to one provider endpoint and honours a blocking penalty.
public actor RateGate {
    private let minimumInterval: TimeInterval
    private var lastCall: Date?
    private var blockedUntil: Date?

    public init(minimumInterval: TimeInterval) {
        self.minimumInterval = minimumInterval
    }

    public func canCall(at date: Date) -> Bool {
        if let blockedUntil, date < blockedUntil { return false }
        if let lastCall, date.timeIntervalSince(lastCall) < minimumInterval { return false }
        return true
    }

    public func waitTime(at date: Date) -> TimeInterval {
        var waits: [TimeInterval] = []
        if let blockedUntil, date < blockedUntil {
            waits.append(blockedUntil.timeIntervalSince(date))
        }
        if let lastCall, date.timeIntervalSince(lastCall) < minimumInterval {
            waits.append(minimumInterval - date.timeIntervalSince(lastCall))
        }
        return waits.max() ?? 0
    }

    public func recordCall(at date: Date) {
        lastCall = date
    }

    public func penalize(until date: Date) {
        if let blockedUntil {
            self.blockedUntil = max(blockedUntil, date)
        } else {
            blockedUntil = date
        }
    }
}
