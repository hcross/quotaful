// SPDX-License-Identifier: Apache-2.0
import Foundation

public struct ProviderConfig: Codable, Identifiable, Sendable, Equatable {
    public var id: String
    public var kind: ProviderKind
    public var enabled: Bool
    public var acquisition: AcquisitionStrategy
    public var displayName: String?
    public var alertThreshold: Double?
    public var manualWindows: [QuotaWindow]

    enum CodingKeys: String, CodingKey {
        case id
        case kind
        case enabled
        case acquisition
        case displayName
        case alertThreshold
        case manualWindows
    }

    public init(
        id: String,
        kind: ProviderKind,
        enabled: Bool = true,
        acquisition: AcquisitionStrategy = AcquisitionStrategy(type: .api),
        displayName: String? = nil,
        alertThreshold: Double? = nil,
        manualWindows: [QuotaWindow] = []
    ) {
        self.id = id
        self.kind = kind
        self.enabled = enabled
        self.acquisition = acquisition
        self.displayName = displayName
        self.alertThreshold = alertThreshold
        self.manualWindows = manualWindows
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        kind = try container.decode(ProviderKind.self, forKey: .kind)
        enabled = try container.decodeIfPresent(Bool.self, forKey: .enabled) ?? true
        acquisition = try container.decodeIfPresent(AcquisitionStrategy.self, forKey: .acquisition)
            ?? AcquisitionStrategy(type: .api)
        displayName = try container.decodeIfPresent(String.self, forKey: .displayName)
        alertThreshold = try container.decodeIfPresent(Double.self, forKey: .alertThreshold)
        manualWindows = try container.decodeIfPresent([QuotaWindow].self, forKey: .manualWindows) ?? []
    }

    public var resolvedDisplayName: String { displayName ?? kind.defaultDisplayName }
    public var resolvedSymbol: String { kind.defaultSymbol }
}

public struct AppConfig: Codable, Sendable, Equatable {
    public var displayMode: DisplayMode
    public var displayBasis: DisplayBasis
    public var innerGauge: Bool
    public var showPercentage: Bool
    public var refreshIntervalSeconds: Int
    public var providers: [ProviderConfig]
    public var icons: [IconSlot]

    public enum CodingKeys: String, CodingKey {
        case displayMode
        case displayBasis
        case innerGauge
        case showPercentage
        case refreshIntervalSeconds
        case providers
        case icons
    }

    public init(
        displayMode: DisplayMode = .focus,
        displayBasis: DisplayBasis = .remaining,
        innerGauge: Bool = true,
        showPercentage: Bool = false,
        refreshIntervalSeconds: Int = 300,
        providers: [ProviderConfig] = AppConfig.defaultProviders,
        icons: [IconSlot]? = nil
    ) {
        self.displayMode = displayMode
        self.displayBasis = displayBasis
        self.innerGauge = innerGauge
        self.showPercentage = showPercentage
        self.refreshIntervalSeconds = max(30, refreshIntervalSeconds)
        self.providers = providers
        self.icons = icons ?? AppConfig.defaultIcons(for: providers)
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        displayMode = try container.decodeIfPresent(DisplayMode.self, forKey: .displayMode) ?? .focus
        displayBasis = try container.decodeIfPresent(DisplayBasis.self, forKey: .displayBasis) ?? .remaining
        innerGauge = try container.decodeIfPresent(Bool.self, forKey: .innerGauge) ?? true
        showPercentage = try container.decodeIfPresent(Bool.self, forKey: .showPercentage) ?? false
        let interval = try container.decodeIfPresent(Int.self, forKey: .refreshIntervalSeconds) ?? 300
        refreshIntervalSeconds = max(30, interval)
        providers = try container.decodeIfPresent([ProviderConfig].self, forKey: .providers)
            ?? AppConfig.defaultProviders
        icons = try container.decodeIfPresent([IconSlot].self, forKey: .icons)
            ?? AppConfig.defaultIcons(for: providers)
        try validate()
    }

    /// Coherence rules that decoding alone cannot express.
    public func validate() throws {
        var seen = Set<String>()
        for (index, provider) in providers.enumerated() {
            if provider.id.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                throw ConfigError(path: "providers[\(index)].id", message: "must not be empty")
            }
            guard seen.insert(provider.id).inserted else {
                throw ConfigError(
                    path: "providers[\(index)].id",
                    message: "duplicate identifier \(provider.id)"
                )
            }
            if let threshold = provider.alertThreshold, !(0...1).contains(threshold) {
                throw ConfigError(
                    path: "providers[\(index)].alertThreshold",
                    message: "must be between 0 and 1"
                )
            }
            for (windowIndex, window) in provider.manualWindows.enumerated() {
                if let threshold = window.alertThreshold, !(0...1).contains(threshold) {
                    throw ConfigError(
                        path: "providers[\(index)].manualWindows[\(windowIndex)].alertThreshold",
                        message: "must be between 0 and 1"
                    )
                }
            }
        }

        for (index, slot) in icons.enumerated() {
            guard let provider = providers.first(where: { $0.id == slot.providerID }) else {
                throw ConfigError(
                    path: "icons[\(index)].provider",
                    message: "unknown provider \(slot.providerID)"
                )
            }
            if !provider.enabled {
                throw ConfigError(
                    path: "icons[\(index)].provider",
                    message: "provider \(provider.id) is disabled"
                )
            }
        }
    }

    public static func defaultIcons(for providers: [ProviderConfig]) -> [IconSlot] {
        providers.filter(\.enabled).map { .provider(provider: $0.id) }
    }

    public static let defaultProviders: [ProviderConfig] = [
        ProviderConfig(id: "claude-teams", kind: .claudeTeams),
        ProviderConfig(
            id: "google-ai",
            kind: .googleAI,
            acquisition: AcquisitionStrategy(type: .cli)
        ),
        ProviderConfig(id: "ollama-cloud", kind: .ollamaCloud),
    ]

    public static var `default`: AppConfig { AppConfig() }
}
