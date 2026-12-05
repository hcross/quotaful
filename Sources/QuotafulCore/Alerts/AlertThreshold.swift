// SPDX-License-Identifier: Apache-2.0
import Foundation

public enum AlertThreshold {
    public static let defaultValue: Double = 0.20

    /// Window override, then provider default, then application default.
    public static func resolve(window: QuotaWindow, provider: ProviderConfig) -> Double {
        window.alertThreshold ?? provider.alertThreshold ?? defaultValue
    }
}
