// SPDX-License-Identifier: Apache-2.0
import Foundation

/// One menu bar chip resolved against the current configuration and state.
public struct StatusChip: Identifiable, Equatable {
    public let id: Int
    public let symbol: String
    public let name: String
    public let fraction: Double?

    public init(id: Int, symbol: String, name: String, fraction: Double?) {
        self.id = id
        self.symbol = symbol
        self.name = name
        self.fraction = fraction
    }
}
