// SPDX-License-Identifier: Apache-2.0
import Foundation

/// A configuration problem, always carrying the JSON path it concerns.
public struct ConfigError: Error, LocalizedError, Equatable, Sendable {
    public let path: String
    public let message: String

    public init(path: String, message: String) {
        self.path = path
        self.message = message
    }

    public var errorDescription: String? {
        path.isEmpty ? message : "\(path): \(message)"
    }
}

extension ConfigError {
    /// Maps any decoding or validation error to a path-bearing configuration error.
    public static func wrapping(_ error: Error) -> ConfigError {
        if let configError = error as? ConfigError { return configError }
        guard let decoding = error as? DecodingError else {
            return ConfigError(path: "", message: error.localizedDescription)
        }
        switch decoding {
        case .dataCorrupted(let context):
            return ConfigError(path: ConfigError.path(context.codingPath), message: context.debugDescription)
        case .keyNotFound(let key, let context):
            return ConfigError(
                path: ConfigError.path(context.codingPath + [key]),
                message: "missing required key"
            )
        case .typeMismatch(_, let context):
            return ConfigError(path: ConfigError.path(context.codingPath), message: context.debugDescription)
        case .valueNotFound(_, let context):
            return ConfigError(path: ConfigError.path(context.codingPath), message: context.debugDescription)
        @unknown default:
            return ConfigError(path: "", message: decoding.localizedDescription)
        }
    }

    static func path(_ codingPath: [CodingKey]) -> String {
        codingPath.reduce(into: "") { result, key in
            if let index = key.intValue {
                result += "[\(index)]"
            } else if result.isEmpty {
                result = key.stringValue
            } else {
                result += ".\(key.stringValue)"
            }
        }
    }
}
