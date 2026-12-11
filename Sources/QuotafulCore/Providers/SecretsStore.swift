// SPDX-License-Identifier: Apache-2.0
import Foundation

/// Quotaful's own secrets, in a `0600` file under Application Support.
///
/// The keychain was the source of repeated prompts: every ad-hoc rebuild
/// changed the code signature, and macOS asked again. A file readable only by
/// the user removes that class of prompts. The Claude token is still read from
/// the CLI's keychain once, then mirrored here for the token's lifetime.
public enum SecretsStore {
    public static var fileURL: URL {
        ConfigStore.directory.appendingPathComponent("credentials.json")
    }

    struct Payload: Codable {
        var ollamaAPIKey: String?
        var claudeToken: String?
        var claudeExpiresAt: Double?
    }

    private static let lock = NSLock()
    private static var loaded = false
    private static var payload = Payload()

    public static func hasOllamaKey() -> Bool {
        ollamaKey() != nil
    }

    public static func ollamaKey() -> String? {
        loadIfNeeded()
        lock.lock()
        defer { lock.unlock() }
        guard let key = payload.ollamaAPIKey, !key.isEmpty else { return nil }
        return key
    }

    public static func saveOllamaKey(_ key: String) {
        loadIfNeeded()
        lock.lock()
        payload.ollamaAPIKey = key
        lock.unlock()
        persist()
    }

    public static func clearOllamaKey() {
        loadIfNeeded()
        lock.lock()
        payload.ollamaAPIKey = nil
        lock.unlock()
        persist()
    }

    public static func claudeToken(now: Date) -> String? {
        loadIfNeeded()
        lock.lock()
        defer { lock.unlock() }
        guard
            let token = payload.claudeToken,
            !token.isEmpty,
            let expires = payload.claudeExpiresAt,
            expires > now.timeIntervalSince1970
        else { return nil }
        return token
    }

    public static func saveClaudeToken(_ token: String, expiresAt: Date) {
        loadIfNeeded()
        lock.lock()
        payload.claudeToken = token
        payload.claudeExpiresAt = expiresAt.timeIntervalSince1970
        lock.unlock()
        persist()
    }

    public static func clearClaudeToken() {
        loadIfNeeded()
        lock.lock()
        payload.claudeToken = nil
        payload.claudeExpiresAt = nil
        lock.unlock()
        persist()
    }

    private static func loadIfNeeded() {
        lock.lock()
        if loaded {
            lock.unlock()
            return
        }
        loaded = true
        lock.unlock()

        guard
            let data = try? Data(contentsOf: fileURL),
            let decoded = try? JSONDecoder().decode(Payload.self, from: data)
        else { return }
        lock.lock()
        payload = decoded
        lock.unlock()
    }

    private static func persist() {
        lock.lock()
        let snapshot = payload
        lock.unlock()

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(snapshot) else { return }
        let directory = fileURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(
            at: directory,
            withIntermediateDirectories: true
        )
        try? data.write(to: fileURL, options: .atomic)
        try? FileManager.default.setAttributes(
            [.posixPermissions: 0o600],
            ofItemAtPath: fileURL.path
        )
    }
}
