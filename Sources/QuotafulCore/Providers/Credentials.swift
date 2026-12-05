// SPDX-License-Identifier: Apache-2.0
import Foundation

import CryptoKit

/// Ambient credential sources. Quotaful reads an existing token in place and
/// never copies, stores or displays it.
public struct CredentialEnvironment: Sendable {
    public var homeDirectory: URL
    public var environment: [String: String]

    public init(homeDirectory: URL, environment: [String: String]) {
        self.homeDirectory = homeDirectory
        self.environment = environment
    }

    public static var live: CredentialEnvironment {
        CredentialEnvironment(
            homeDirectory: FileManager.default.homeDirectoryForCurrentUser,
            environment: ProcessInfo.processInfo.environment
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
        guard let data = try? Data(contentsOf: url) else {
            throw CredentialError(
                "Missing \(displayPath(url)). Run `claude` to sign in."
            )
        }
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
                "\(displayPath(url)) carries no Claude OAuth token. Run `claude` to sign in."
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
        environment: CredentialEnvironment
    ) throws -> OllamaAuthentication {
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
