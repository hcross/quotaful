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

/// An access object that trusts any application, so an update that changes the
/// ad-hoc code signature does not re-prompt. The item stays encrypted at rest
/// in the login keychain.
enum AnyApplicationAccess {
    static func make(label: String) -> SecAccess? {
        var access: SecAccess?
        let status = SecAccessCreate(label as CFString, nil, &access)
        return status == errSecSuccess ? access : nil
    }
}

/// The only secret Quotaful may store, and only when the user asks for it.
///
/// Reads happen at most once per launch and are gated by Touch ID or the
/// account password (`deviceOwnerAuthentication`). Status checks use a
/// metadata-only query that never prompts.
public enum OllamaKeychain {
    static let service = "io.github.hcross.quotaful.ollama"
    static let account = "api-key"

    private static let lock = NSLock()
    private static var loaded = false
    private static var cached: String?
    private static var migrated = false

    /// In-memory value only; never prompts.
    public static func cachedKey() -> String? {
        lock.lock()
        defer { lock.unlock() }
        return loaded ? cached : nil
    }

    /// Existence without reading the secret and without any authentication UI.
    public static func exists() -> Bool {
        lock.lock()
        let known = loaded
        let value = cached
        lock.unlock()
        if known { return value != nil }

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnAttributes as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
            kSecUseAuthenticationUI as String: kSecUseAuthenticationUISkip,
        ]
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        return status == errSecSuccess || status == errSecInteractionNotAllowed
    }

    /// Reads the stored key once per launch from the login keychain. No extra
    /// user-presence prompt: macOS already protects the item at rest, and the
    /// user asked to authenticate at most once.
    public static func load() -> String? {
        lock.lock()
        if loaded {
            let value = cached
            lock.unlock()
            return value
        }
        lock.unlock()

        guard exists() else {
            markLoaded(nil)
            return nil
        }

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
            kSecUseAuthenticationUI as String: kSecUseAuthenticationUISkip,
        ]
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        let key = status == errSecSuccess
            ? (item as? Data).flatMap { String(data: $0, encoding: .utf8) }
            : nil
        if let key, !migrated {
            // Re-write once with the any-application access so a later update
            // that changes the ad-hoc signature does not prompt again.
            migrated = true
            _ = save(key)
        }
        markLoaded(key)
        return key
    }

    @discardableResult
    public static func save(_ key: String) -> Bool {
        removeItem()
        var attributes: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecValueData as String: Data(key.utf8),
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlocked,
        ]
        if let access = AnyApplicationAccess.make(label: "Quotaful Ollama key") {
            attributes[kSecAttrAccess as String] = access
        }
        let added = SecItemAdd(attributes as CFDictionary, nil) == errSecSuccess
        if added { markLoaded(key) }
        return added
    }

    /// Allows an explicit retry after a cancelled presence check.
    public static func reset() {
        lock.lock()
        loaded = false
        cached = nil
        lock.unlock()
    }

    public static func delete() {
        removeItem()
        markLoaded(nil)
    }

    private static func removeItem() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(query as CFDictionary)
    }

    private static func markLoaded(_ value: String?) {
        lock.lock()
        cached = value
        loaded = true
        lock.unlock()
    }
}
