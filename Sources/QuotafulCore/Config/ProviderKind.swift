// SPDX-License-Identifier: Apache-2.0
import Foundation

public enum ProviderKind: String, Codable, Sendable, CaseIterable {
    case googleAI = "google-ai"
    case claudeTeams = "claude-teams"
    case ollamaCloud = "ollama-cloud"

    public var defaultDisplayName: String {
        switch self {
        case .googleAI: return "Google AI"
        case .claudeTeams: return "Claude Teams"
        case .ollamaCloud: return "Ollama Cloud"
        }
    }

    public var defaultSymbol: String {
        switch self {
        case .googleAI: return "sparkles"
        case .claudeTeams: return "brain.head.profile"
        case .ollamaCloud: return "cloud"
        }
    }
}

public enum AcquisitionType: String, Codable, Sendable, CaseIterable {
    case api
    /// Runs a command from the provider's own CLI and parses its output.
    case cli
    case localLog = "local-log"
    case webSession = "web-session"
    case manual
}

/// How a provider's numbers are obtained. Endpoint hosts are fixed inside the
/// adapter, never configured: a configurable host plus a bearer token is a
/// token-exfiltration primitive.
public struct AcquisitionStrategy: Codable, Sendable, Equatable {
    public var type: AcquisitionType

    public init(type: AcquisitionType = .api) {
        self.type = type
    }
}

public enum DisplayMode: String, Codable, Sendable, CaseIterable {
    case focus
    case multi

    /// `text` was removed; an existing configuration that still declares it is
    /// read as `focus` instead of failing.
    public init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        switch raw {
        case "focus": self = .focus
        case "multi": self = .multi
        case "text": self = .focus
        default:
            throw DecodingError.dataCorruptedError(
                in: try decoder.singleValueContainer(),
                debugDescription: "displayMode must be focus or multi"
            )
        }
    }
}

/// What the whole application displays: the remaining quota or the used one.
public enum DisplayBasis: String, Codable, Sendable, CaseIterable {
    case remaining
    case used
}
