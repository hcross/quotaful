// SPDX-License-Identifier: Apache-2.0
import Foundation
import Security

public enum AuthenticationSource: String, Sendable, Equatable, CaseIterable {
    case claudeFile
    case claudeKeychain
    case geminiFile
    case antigravityCLI
    case ollamaSessionKey
    case ollamaStoredKey
    case ollamaEnvironment
    case ollamaDeviceKey
    case missing
}

public enum ProviderCLI {
    /// The official login command for a provider. Fixed strings only, never
    /// built from user input.
    public static func loginCommand(for kind: ProviderKind) -> String {
        switch kind {
        case .claudeTeams: return "claude"
        case .googleAI: return "agy login"
        case .ollamaCloud: return "ollama signin"
        }
    }

    public static func binary(for kind: ProviderKind) -> String {
        switch kind {
        case .claudeTeams: return "claude"
        case .googleAI: return "agy"
        case .ollamaCloud: return "ollama"
        }
    }
}

public enum AuthenticationInspector {
    /// Reports where a credential would come from, without exposing it.
    public static func source(
        for kind: ProviderKind,
        environment: CredentialEnvironment,
        sessionKey: String? = nil,
        storedKey: String? = nil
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
            if let storedKey, !storedKey.isEmpty { return .ollamaStoredKey }
            if let key = environment.environment["OLLAMA_API_KEY"], !key.isEmpty {
                return .ollamaEnvironment
            }
            if let data = try? Data(contentsOf: environment.ollamaDeviceKeyURL),
               (try? OllamaDeviceKey.parse(pem: data)) != nil {
                return .ollamaDeviceKey
            }
            return .missing
        }
    }
}

/// The only secret Quotaful may store, and only when the user asks for it.
public enum OllamaKeychain {
    static let service = "io.github.hcross.quotaful.ollama"
    static let account = "api-key"

    public static func load() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var item: CFTypeRef?
        guard
            SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
            let data = item as? Data,
            let key = String(data: data, encoding: .utf8),
            !key.isEmpty
        else { return nil }
        return key
    }

    @discardableResult
    public static func save(_ key: String) -> Bool {
        delete()
        let attributes: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecValueData as String: Data(key.utf8),
        ]
        return SecItemAdd(attributes as CFDictionary, nil) == errSecSuccess
    }

    public static func delete() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(query as CFDictionary)
    }
}
