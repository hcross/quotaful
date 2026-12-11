// SPDX-License-Identifier: Apache-2.0
import Foundation

public enum ProviderRegistry {
    /// Builds one adapter per enabled provider entry, in configuration order.
    public static func makeProviders(
        from config: AppConfig,
        transport: any HTTPTransport = URLSessionTransport(),
        environment: CredentialEnvironment = .live,
        ollamaSessionKey: String? = nil,
        ollamaStoredKeyProvider: @escaping @Sendable () -> String? = { SecretsStore.ollamaKey() },
        clock: @escaping @Sendable () -> Date = { Date() }
    ) -> [any QuotaProviding] {
        config.providers
            .filter { $0.enabled }
            .map { providerConfig -> any QuotaProviding in
                switch providerConfig.kind {
                case .claudeTeams:
                    return ClaudeTeamsProvider(
                        config: providerConfig,
                        transport: transport,
                        environment: environment,
                        clock: clock
                    )
                case .googleAI:
                    return GoogleAIProvider(
                        config: providerConfig,
                        transport: transport,
                        environment: environment,
                        clock: clock
                    )
                case .ollamaCloud:
                    return OllamaCloudProvider(
                        config: providerConfig,
                        transport: transport,
                        environment: environment,
                        sessionKey: ollamaSessionKey,
                        storedKeyProvider: ollamaStoredKeyProvider,
                        clock: clock
                    )
                }
            }
    }
}
