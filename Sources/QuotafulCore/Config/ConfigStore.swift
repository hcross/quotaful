// SPDX-License-Identifier: Apache-2.0
import Foundation

public enum ConfigStore {
    public static var directory: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/Quotaful", isDirectory: true)
    }

    public static var configURL: URL {
        directory.appendingPathComponent("config.json")
    }

    public static var historyDirectory: URL {
        directory.appendingPathComponent("history", isDirectory: true)
    }

    public static var alertStateURL: URL {
        directory.appendingPathComponent("alert-state.json")
    }

    public static func decode(_ data: Data) throws -> AppConfig {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        do {
            return try decoder.decode(AppConfig.self, from: data)
        } catch {
            throw ConfigError.wrapping(error)
        }
    }

    public static func encode(_ config: AppConfig) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(config)
    }

    /// Reads the configuration, creating the default file when none exists.
    public static func loadOrCreate() throws -> AppConfig {
        if !FileManager.default.fileExists(atPath: configURL.path) {
            try save(.default)
        }
        return try decode(Data(contentsOf: configURL))
    }

    public static func save(_ config: AppConfig) throws {
        try FileManager.default.createDirectory(
            at: directory,
            withIntermediateDirectories: true
        )
        try encode(config).write(to: configURL, options: .atomic)
    }

    /// Creates the file when missing so the reveal action never fails.
    @discardableResult
    public static func ensureExists() -> URL {
        if !FileManager.default.fileExists(atPath: configURL.path) {
            try? save(.default)
        }
        return configURL
    }
}
