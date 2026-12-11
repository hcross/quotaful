// SPDX-License-Identifier: Apache-2.0
import Foundation

public protocol QuotaProviding: Sendable {
    var id: String { get }
    var kind: ProviderKind { get }
    var displayName: String { get }
    var symbol: String { get }
    func snapshot() async -> ProviderSnapshot
}

extension QuotaProviding {
    public func unavailable(_ reason: String, at now: Date) -> ProviderSnapshot {
        ProviderSnapshot.unavailable(
            id: id,
            displayName: displayName,
            symbol: symbol,
            reason: reason,
            producedAt: now
        )
    }

    public func ready(_ windows: [QuotaWindow], at now: Date) -> ProviderSnapshot {
        ProviderSnapshot.available(
            id: id,
            displayName: displayName,
            symbol: symbol,
            windows: windows,
            producedAt: now
        )
    }

    /// The manual escape hatch shared by every adapter.
    public func manualSnapshot(from config: ProviderConfig, at now: Date) -> ProviderSnapshot {
        guard !config.manualWindows.isEmpty else {
            return unavailable(
                "Manual mode is selected but `manualWindows` is empty. Add a window to the configuration.",
                at: now
            )
        }
        return ready(config.manualWindows, at: now)
    }
}

enum ISO8601 {
    static func parse(_ string: String?) -> Date? {
        guard let string, !string.isEmpty else { return nil }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = formatter.date(from: string) { return date }
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: string)
    }
}
