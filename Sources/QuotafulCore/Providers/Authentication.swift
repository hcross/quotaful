// SPDX-License-Identifier: Apache-2.0
import Foundation

public enum AuthenticationSource: String, Sendable, Equatable, CaseIterable {
    case claudeFile
    case claudeKeychain
    case geminiFile
    case antigravityCLI
    case ollamaSessionKey
    case ollamaStoredKey
    case ollamaEnvironment
    case missing
}

public enum ProviderCLI {
    /// Ollama's balance endpoint takes an API key only; the key page is the
    /// connection entry point for that provider.
    public static let ollamaAPIKeys = URL(string: "https://ollama.com/settings/keys")

    /// The official login command, or `nil` when the provider has none.
    public static func loginCommand(for kind: ProviderKind) -> String? {
        switch kind {
        case .claudeTeams: return "claude"
        case .googleAI: return "agy login"
        case .ollamaCloud: return nil
        }
    }

    public static func binary(for kind: ProviderKind) -> String? {
        switch kind {
        case .claudeTeams: return "claude"
        case .googleAI: return "agy"
        case .ollamaCloud: return nil
        }
    }
}

public enum AuthenticationInspector {
    /// Reports where a credential would come from, without exposing it.
    public static func source(
        for kind: ProviderKind,
        environment: CredentialEnvironment,
        sessionKey: String? = nil,
        storedKeyExists: Bool = false
    ) -> AuthenticationSource {
        switch kind {
        case .claudeTeams:
            if FileManager.default.fileExists(atPath: environment.claudeCredentialsURL.path) {
                return .claudeFile
            }
            if environment.keychainExists("Claude Code-credentials") {
                return .claudeKeychain
            }
            return .missing

        case .googleAI:
            if environment.cliExists("agy") { return .antigravityCLI }
            guard let data = try? Data(contentsOf: environment.geminiCredentialsURL) else {
                return .missing
            }
            struct File: Decodable { let access_token: String? }
            guard
                let file = try? JSONDecoder().decode(File.self, from: data),
                let token = file.access_token,
                !token.isEmpty
            else { return .missing }
            return .geminiFile

        case .ollamaCloud:
            if let sessionKey, !sessionKey.isEmpty { return .ollamaSessionKey }
            if let key = environment.environment["OLLAMA_API_KEY"], !key.isEmpty {
                return .ollamaEnvironment
            }
            if storedKeyExists { return .ollamaStoredKey }
            return .missing
        }
    }
}
