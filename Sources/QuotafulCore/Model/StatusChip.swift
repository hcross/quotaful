// SPDX-License-Identifier: Apache-2.0
import Foundation

/// One menu bar chip resolved against the current configuration and state.
public struct StatusChip: Identifiable, Equatable {
    public let id: Int
    public let symbol: String
    public let name: String
    public let fraction: Double?
    public let kind: ProviderKind?
    public let failure: String?

    public init(
        id: Int,
        symbol: String,
        name: String,
        fraction: Double?,
        kind: ProviderKind? = nil,
        failure: String? = nil
    ) {
        self.id = id
        self.symbol = symbol
        self.name = name
        self.fraction = fraction
        self.kind = kind
        self.failure = failure
    }
}
