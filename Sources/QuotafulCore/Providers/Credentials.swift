// SPDX-License-Identifier: Apache-2.0
import Foundation

import CryptoKit

/// Ambient credential sources. Quotaful reads an existing token in place and
/// never copies, stores or displays it.
public struct CredentialEnvironment: Sendable {
    public var homeDirectory: URL
    public var environment: [String: String]
    /// Keychain access is explicit: the default reader returns nothing, so a
    /// test environment never escapes to the real login keychain.
    public var keychainReader: @Sendable (String) -> Data?
    /// Existence check that never reads the secret.
    public var keychainExists: @Sendable (String) -> Bool
    /// Whether a CLI binary resolves on the user's login shell.
    public var cliExists: @Sendable (String) -> Bool
    /// Whether Quotaful may mirror the Claude token in its own keychain item.
    /// Off by default so a test environment never touches the real keychain.
    public var useMirrorStore: Bool

    public init(
        homeDirectory: URL,
        environment: [String: String],
        keychainReader: @escaping @Sendable (String) -> Data? = { _ in nil },
        keychainExists: @escaping @Sendable (String) -> Bool = { _ in false },
        cliExists: @escaping @Sendable (String) -> Bool = { _ in false },
        useMirrorStore: Bool = false
    ) {
        self.homeDirectory = homeDirectory
        self.environment = environment
        self.keychainReader = keychainReader
        self.keychainExists = keychainExists
        self.cliExists = cliExists
        self.useMirrorStore = useMirrorStore
    }

    public static var live: CredentialEnvironment {
        CredentialEnvironment(
            homeDirectory: FileManager.default.homeDirectoryForCurrentUser,
            environment: ProcessInfo.processInfo.environment,
            keychainReader: { service in
                Credentials.keychainCredential(service: service)
            },
            keychainExists: { service in
                Credentials.keychainItemExists(service: service)
            },
            cliExists: { binary in
                LocalCLI.resolve(binary) != nil
            },
            useMirrorStore: true
        )
    }

    public var claudeCredentialsURL: URL {
        homeDirectory
            .appendingPathComponent(".claude", isDirectory: true)
            .appendingPathComponent(".credentials.json")
    }

    public var geminiCredentialsURL: URL {
        homeDirectory
            .appendingPathComponent(".gemini", isDirectory: true)
            .appendingPathComponent("oauth_creds.json")
    }

    public var geminiSettingsURL: URL {
        homeDirectory
            .appendingPathComponent(".gemini", isDirectory: true)
            .appendingPathComponent("settings.json")
    }

    public var ollamaDeviceKeyURL: URL {
        homeDirectory
            .appendingPathComponent(".ollama", isDirectory: true)
            .appendingPathComponent("id_ed25519")
    }
}

private final class CredentialCache {
    static let shared = CredentialCache()

    private let lock = NSLock()
    private var values: [String: (value: String, expiry: Date)] = [:]
    private var blocked: [String: Date] = [:]

    func get(_ key: String, now: Date) -> String? {
        lock.lock()
        defer { lock.unlock() }
        guard let entry = values[key], entry.expiry > now else {
            values.removeValue(forKey: key)
            return nil
        }
        return entry.value
    }

    func isBlocked(_ key: String, now: Date) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        guard let until = blocked[key] else { return false }
        if until <= now {
            blocked.removeValue(forKey: key)
            return false
        }
        return true
    }

    func block(_ key: String, until: Date) {
        lock.lock()
        blocked[key] = until
        lock.unlock()
    }

    func clear(_ key: String) {
        lock.lock()
        values.removeValue(forKey: key)
        lock.unlock()
    }

    func set(_ key: String, value: String, ttl: TimeInterval, now: Date) {
        lock.lock()
        defer { lock.unlock() }
        values[key] = (value, now.addingTimeInterval(ttl))
    }
}

/// Quotaful's own copy of the Claude token, in the login keychain. Reading it
/// does not touch Anthropic's item and does not prompt while the login keychain
/// is unlocked. The copy expires with the token and is cleared on a 401.
private enum ClaudeTokenStore {
    static let service = "io.github.hcross.quotaful.claude"
    static let account = "oauth-token"

    struct Record: Codable {
        let token: String
        let expiresAt: Double
    }

    private static var migrated = false

    static func load(now: Date) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
            kSecUseAuthenticationUI as String: kSecUseAuthenticationUISkip,
        ]
        var item: CFTypeRef?
        guard
            SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
            let data = item as? Data,
            let record = try? JSONDecoder().decode(Record.self, from: data),
            record.expiresAt > now.timeIntervalSince1970
        else { return nil }
        if !migrated {
            migrated = true
            save(
                token: record.token,
                expiresAt: Date(timeIntervalSince1970: record.expiresAt)
            )
        }
        return record.token
    }

    static func save(token: String, expiresAt: Date) {
        clear()
        let record = Record(token: token, expiresAt: expiresAt.timeIntervalSince1970)
        guard let data = try? JSONEncoder().encode(record) else { return }
        var attributes: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlocked,
        ]
        if let access = AnyApplicationAccess.make(label: "Quotaful Claude token") {
            attributes[kSecAttrAccess as String] = access
        }
        SecItemAdd(attributes as CFDictionary, nil)
    }

    static func clear() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(query as CFDictionary)
    }
}

public struct CredentialError: Error, LocalizedError, Equatable, Sendable {
    public let message: String

    public init(_ message: String) {
        self.message = message
    }

    public var errorDescription: String? { message }
}

public enum Credentials {
    // MARK: - Claude

    public static func claudeAccessToken(
        environment: CredentialEnvironment,
        now: Date = Date()
    ) throws -> String {
        let cacheKey = "claude:" + environment.claudeCredentialsURL.path
        if let cached = CredentialCache.shared.get(cacheKey, now: now) {
            return cached
        }
        // Quotaful mirrors the token in its own keychain item so the user
        // authenticates once per token lifetime, not on every launch.
        if environment.useMirrorStore, let persisted = ClaudeTokenStore.load(now: now) {
            CredentialCache.shared.set(cacheKey, value: persisted, ttl: 3_600, now: now)
            return persisted
        }
        if CredentialCache.shared.isBlocked(cacheKey, now: now) {
            throw CredentialError(
                "Claude credential unavailable after a refused prompt. Run `claude` or retry in a few minutes."
            )
        }
        do {
            let resolved = try resolveClaudeToken(environment: environment, now: now)
            CredentialCache.shared.set(cacheKey, value: resolved.token, ttl: 3_600, now: now)
            if environment.useMirrorStore {
                ClaudeTokenStore.save(token: resolved.token, expiresAt: resolved.expiresAt)
            }
            return resolved.token
        } catch {
            CredentialCache.shared.block(cacheKey, until: now.addingTimeInterval(300))
            throw error
        }
    }

    /// Called when the provider rejects the token, so the next attempt reads
    /// the fresh one from the CLI.
    public static func clearClaudeTokenCache(environment: CredentialEnvironment) {
        CredentialCache.shared.clear("claude:" + environment.claudeCredentialsURL.path)
        if environment.useMirrorStore {
            ClaudeTokenStore.clear()
        }
    }

    private static func resolveClaudeToken(
        environment: CredentialEnvironment,
        now: Date
    ) throws -> (token: String, expiresAt: Date) {
        let url = environment.claudeCredentialsURL
        if let data = try? Data(contentsOf: url) {
            return try parseClaude(data: data, source: displayPath(url), now: now)
        }
        if let data = environment.keychainReader("Claude Code-credentials") {
            return try parseClaude(
                data: data,
                source: "the keychain item 'Claude Code-credentials'",
                now: now
            )
        }
        throw CredentialError(
            "Missing \(displayPath(url)) and the keychain item 'Claude Code-credentials'. "
                + "Run `claude` to sign in."
        )
    }

    private static func parseClaude(
        data: Data,
        source: String,
        now: Date
    ) throws -> (token: String, expiresAt: Date) {
        struct File: Decodable {
            struct OAuth: Decodable {
                let accessToken: String
                let expiresAt: Double?
            }
            let claudeAiOauth: OAuth?
        }
        guard
            let file = try? JSONDecoder().decode(File.self, from: data),
            let oauth = file.claudeAiOauth,
            !oauth.accessToken.isEmpty
        else {
            throw CredentialError(
                "\(source) carries no Claude OAuth token. Run `claude` to sign in."
            )
        }
        if let expiresAt = oauth.expiresAt {
            let expiry = Date(timeIntervalSince1970: expiresAt / 1_000)
            if expiry <= now {
                throw CredentialError(
                    "The Claude OAuth token has expired. Run `claude` to refresh it."
                )
            }
            return (oauth.accessToken, expiry)
        }
        return (oauth.accessToken, now.addingTimeInterval(3_600))
    }

    /// Metadata-only query with UI skipped: never prompts, never reads the secret.
    static func keychainItemExists(service: String) -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecReturnAttributes as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
            kSecUseAuthenticationUI as String: kSecUseAuthenticationUISkip,
        ]
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        return status == errSecSuccess || status == errSecInteractionNotAllowed
    }

    /// Reads a generic password through the system `security` tool, never
    /// through a shell. Returns `nil` on timeout, refusal or missing item.
    static func keychainCredential(service: String, timeout: TimeInterval = 15) -> Data? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/security")
        process.arguments = ["find-generic-password", "-s", service, "-w"]
        let output = Pipe()
        process.standardOutput = output
        process.standardError = Pipe()

        let finished = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in finished.signal() }
        do {
            try process.run()
        } catch {
            return nil
        }
        if finished.wait(timeout: .now() + timeout) == .timedOut {
            process.terminate()
            return nil
        }
        guard process.terminationStatus == 0 else { return nil }
        let data = output.fileHandleForReading.readDataToEndOfFile()
        return data.isEmpty ? nil : data
    }

    // MARK: - Google

    public static func googleAccessToken(
        environment: CredentialEnvironment,
        now: Date = Date()
    ) throws -> String {
        let url = environment.geminiCredentialsURL
        guard let data = try? Data(contentsOf: url) else {
            throw CredentialError(
                "Missing \(displayPath(url)). Run `gemini` to sign in."
            )
        }
        struct File: Decodable {
            let access_token: String?
            let expiry_date: Double?
        }
        guard
            let file = try? JSONDecoder().decode(File.self, from: data),
            let token = file.access_token,
            !token.isEmpty
        else {
            throw CredentialError(
                "\(displayPath(url)) carries no access token. Run `gemini` to sign in."
            )
        }
        if let expiryDate = file.expiry_date {
            let expiry = Date(timeIntervalSince1970: expiryDate / 1_000)
            if expiry <= now {
                throw CredentialError(
                    "The Gemini CLI token has expired. Run `gemini` to refresh it."
                )
            }
        }
        return token
    }

    public static func googleProject(environment: CredentialEnvironment) throws -> String {
        if let project = environment.environment["GOOGLE_CLOUD_PROJECT"],
           !project.trimmingCharacters(in: .whitespaces).isEmpty {
            return project
        }
        if let data = try? Data(contentsOf: environment.geminiSettingsURL),
           let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let project = object["project"] as? String,
           !project.trimmingCharacters(in: .whitespaces).isEmpty {
            return project
        }
        throw CredentialError(
            "No Google Cloud project resolved. Export GOOGLE_CLOUD_PROJECT."
        )
    }

    // MARK: - Ollama

    /// Ollama Cloud's balance endpoint accepts an API key only. Resolution is
    /// session key, then environment, then the stored key — the last one is
    /// what may trigger one Touch ID prompt, and only when it is needed.
    public static func ollamaAPIKey(
        environment: CredentialEnvironment,
        sessionKey: String? = nil,
        storedKeyProvider: @Sendable () -> String? = { nil }
    ) throws -> String {
        if let sessionKey, !sessionKey.trimmingCharacters(in: .whitespaces).isEmpty {
            return sessionKey
        }
        if let key = environment.environment["OLLAMA_API_KEY"],
           !key.trimmingCharacters(in: .whitespaces).isEmpty {
            return key
        }
        if let stored = storedKeyProvider(),
           !stored.trimmingCharacters(in: .whitespaces).isEmpty {
            return stored
        }
        throw CredentialError(
            "Ollama Cloud balance requires an API key. Create one at "
                + "https://ollama.com/settings/keys and paste it in Settings, "
                + "or export OLLAMA_API_KEY."
        )
    }

    static func displayPath(_ url: URL) -> String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let path = url.path
        if path.hasPrefix(home) {
            return "~" + path.dropFirst(home.count)
        }
        return path
    }
}
