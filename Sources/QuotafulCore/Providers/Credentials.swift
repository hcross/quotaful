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

    public init(
        homeDirectory: URL,
        environment: [String: String],
        keychainReader: @escaping @Sendable (String) -> Data? = { _ in nil },
        keychainExists: @escaping @Sendable (String) -> Bool = { _ in false },
        cliExists: @escaping @Sendable (String) -> Bool = { _ in false }
    ) {
        self.homeDirectory = homeDirectory
        self.environment = environment
        self.keychainReader = keychainReader
        self.keychainExists = keychainExists
        self.cliExists = cliExists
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
            }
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
        let url = environment.claudeCredentialsURL
        if let data = try? Data(contentsOf: url) {
            return try parseClaude(data: data, source: displayPath(url), now: now)
        }
        // Claude Code stores the same OAuth payload in the login keychain on
        // some installs. Read it in place, with a timeout so a locked keychain
        // cannot block the refresh cycle.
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

    private static func parseClaude(data: Data, source: String, now: Date) throws -> String {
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
        }
        return oauth.accessToken
    }

    /// Metadata-only existence check: `security` without `-w` never prints the
    /// secret, so a status refresh cannot trigger a keychain disclosure.
    static func keychainItemExists(service: String, timeout: TimeInterval = 3) -> Bool {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/security")
        process.arguments = ["find-generic-password", "-s", service]
        process.standardOutput = Pipe()
        process.standardError = Pipe()
        let finished = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in finished.signal() }
        do {
            try process.run()
        } catch {
            return false
        }
        if finished.wait(timeout: .now() + timeout) == .timedOut {
            process.terminate()
            return false
        }
        return process.terminationStatus == 0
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

    public enum OllamaAuthentication: Sendable {
        case bearer(String)
        case deviceKey(OllamaDeviceKey)
    }

    public static func ollamaAuthentication(
        environment: CredentialEnvironment,
        sessionKey: String? = nil,
        storedKey: String? = nil
    ) throws -> OllamaAuthentication {
        if let sessionKey, !sessionKey.trimmingCharacters(in: .whitespaces).isEmpty {
            return .bearer(sessionKey)
        }
        if let storedKey, !storedKey.trimmingCharacters(in: .whitespaces).isEmpty {
            return .bearer(storedKey)
        }
        if let key = environment.environment["OLLAMA_API_KEY"],
           !key.trimmingCharacters(in: .whitespaces).isEmpty {
            return .bearer(key)
        }
        let url = environment.ollamaDeviceKeyURL
        guard let data = try? Data(contentsOf: url) else {
            throw CredentialError(
                "No Ollama credential: export OLLAMA_API_KEY or run `ollama signin` "
                + "(expected \(displayPath(url)))."
            )
        }
        return .deviceKey(try OllamaDeviceKey.parse(pem: data))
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
