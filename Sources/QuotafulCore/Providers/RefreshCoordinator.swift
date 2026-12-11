// SPDX-License-Identifier: Apache-2.0
import Foundation

/// What the UI renders for one provider after a refresh cycle.
public struct ProviderState: Sendable, Equatable, Identifiable {
    public let providerID: String
    public let kind: ProviderKind
    public let displayName: String
    public let symbol: String
    /// Fresh values, or the last good snapshot when the refresh failed.
    public let snapshot: ProviderSnapshot?
    /// The current failure, if any, shown as a non-blocking notice.
    public let failure: String?
    /// True when `snapshot` predates the last failure.
    public let isStale: Bool

    public var id: String { providerID }

    public init(
        providerID: String,
        kind: ProviderKind,
        displayName: String,
        symbol: String,
        snapshot: ProviderSnapshot?,
        failure: String?,
        isStale: Bool
    ) {
        self.providerID = providerID
        self.kind = kind
        self.displayName = displayName
        self.symbol = symbol
        self.snapshot = snapshot
        self.failure = failure
        self.isStale = isStale
    }

    public var windows: [QuotaWindow] { snapshot?.windows ?? [] }

    public var remainingFraction: Double? {
        QuotaAggregation.meanFraction(of: windows)
    }

    public func meanFraction(basis: DisplayBasis, at now: Date = Date()) -> Double? {
        QuotaAggregation.meanFraction(of: windows, basis: basis, at: now)
    }

    /// The weekly allowance, which drives the main pie and the chip value.
    public var weeklyWindow: QuotaWindow? {
        windows.first {
            $0.id == "weekly" || $0.label.lowercased().contains("weekly")
        }
    }

    /// The 5-hour allowance, which drives the inner sector.
    public var fiveHourWindow: QuotaWindow? {
        windows.first {
            $0.id == "5h"
                || $0.label.lowercased().contains("five hour")
                || $0.label.lowercased().contains("5-hour")
        }
    }

    /// Every other allowance, shown as a rim and a labelled line.
    public var otherWindows: [QuotaWindow] {
        let weekly = weeklyWindow
        let five = fiveHourWindow
        return windows.filter { $0 != weekly && $0 != five }
    }
}

/// Runs one refresh cycle over every enabled provider and remembers the last
/// successful snapshot of each. A failure never erases a previous success.
public actor RefreshCoordinator {
    private var lastGood: [String: ProviderSnapshot] = [:]

    public init() {}

    public func refresh(_ providers: [any QuotaProviding]) async -> [ProviderState] {
        let results = await withTaskGroup(
            of: (String, ProviderSnapshot).self,
            returning: [String: ProviderSnapshot].self
        ) { group in
            for provider in providers {
                group.addTask { (provider.id, await provider.snapshot()) }
            }
            var collected: [String: ProviderSnapshot] = [:]
            for await (id, snapshot) in group {
                collected[id] = snapshot
            }
            return collected
        }

        var states: [ProviderState] = []
        for provider in providers {
            guard let snapshot = results[provider.id] else { continue }
            if snapshot.isAvailable {
                lastGood[provider.id] = snapshot
                states.append(
                    ProviderState(
                        providerID: provider.id,
                        kind: provider.kind,
                        displayName: provider.displayName,
                        symbol: provider.symbol,
                        snapshot: snapshot,
                        failure: nil,
                        isStale: false
                    )
                )
            } else {
                let retained = lastGood[provider.id]
                states.append(
                    ProviderState(
                        providerID: provider.id,
                        kind: provider.kind,
                        displayName: provider.displayName,
                        symbol: provider.symbol,
                        snapshot: retained,
                        failure: snapshot.unavailableReason,
                        isStale: retained != nil
                    )
                )
            }
        }
        return states
    }

    public func reset() {
        lastGood.removeAll()
    }
}
