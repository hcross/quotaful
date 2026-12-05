// SPDX-License-Identifier: Apache-2.0
import Foundation

/// One menu bar slot in `multi` mode.
public enum IconSlot: Codable, Sendable, Equatable, Hashable {
    case provider(provider: String)
    case window(provider: String, window: String)

    public var providerID: String {
        switch self {
        case .provider(let provider): return provider
        case .window(let provider, _): return provider
        }
    }

    private enum CodingKeys: String, CodingKey {
        case target
        case provider
        case window
    }

    private enum Target: String, Codable {
        case provider
        case window
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let target = try container.decode(Target.self, forKey: .target)
        let provider = try container.decode(String.self, forKey: .provider)
        switch target {
        case .provider:
            self = .provider(provider: provider)
        case .window:
            let window = try container.decode(String.self, forKey: .window)
            self = .window(provider: provider, window: window)
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .provider(let provider):
            try container.encode(Target.provider, forKey: .target)
            try container.encode(provider, forKey: .provider)
        case .window(let provider, let window):
            try container.encode(Target.window, forKey: .target)
            try container.encode(provider, forKey: .provider)
            try container.encode(window, forKey: .window)
        }
    }
}
