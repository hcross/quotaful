// SPDX-License-Identifier: Apache-2.0
import Foundation
import CryptoKit

public struct OllamaDeviceKeyError: Error, LocalizedError, Equatable, Sendable {
    public let message: String
    public init(_ message: String) { self.message = message }
    public var errorDescription: String? { message }
}

/// The Ed25519 device key created by `ollama signin` at `~/.ollama/id_ed25519`.
///
/// The scheme comes from Ollama's client source, not from its documentation:
/// sign the bytes `<METHOD>,<request URI>` (with `ts` already in the query),
/// and send the signature as an SSH signature blob in `Authorization`, without
/// a `Bearer` prefix.
public struct OllamaDeviceKey: Sendable {
    private let seed: Data
    public let publicKeyBytes: Data
    private let publicKeyBlob: Data

    // MARK: - Parsing

    public static func parse(pem: Data) throws -> OllamaDeviceKey {
        let text = String(decoding: pem, as: UTF8.self)
        let begin = "-----BEGIN OPENSSH PRIVATE KEY-----"
        let end = "-----END OPENSSH PRIVATE KEY-----"
        guard let beginRange = text.range(of: begin),
              let endRange = text.range(of: end),
              beginRange.upperBound <= endRange.lowerBound
        else {
            throw OllamaDeviceKeyError(
                "The Ollama device key is not an OpenSSH private key. Run `ollama signin`."
            )
        }
        let body = text[beginRange.upperBound..<endRange.lowerBound]
            .components(separatedBy: .whitespacesAndNewlines)
            .joined()
        guard let blob = Data(base64Encoded: body) else {
            throw OllamaDeviceKeyError("The Ollama device key is not valid base64.")
        }

        var reader = ByteReader(blob)
        let magic = try reader.bytes(count: 15)
        guard magic == Data("openssh-key-v1\u{0}".utf8) else {
            throw OllamaDeviceKeyError("Unsupported OpenSSH key container.")
        }
        let cipher = try reader.string()
        let kdf = try reader.string()
        _ = try reader.string()
        let keyCount = try reader.uint32()
        guard keyCount == 1 else {
            throw OllamaDeviceKeyError("The Ollama device key must contain exactly one key.")
        }
        let publicBlob = try reader.string()
        let privateBlock = try reader.string()

        guard cipher == Data("none".utf8), kdf == Data("none".utf8) else {
            throw OllamaDeviceKeyError(
                "The Ollama device key is encrypted. Run `ollama signin` to regenerate an unencrypted Ed25519 key."
            )
        }

        var privateReader = ByteReader(privateBlock)
        let check1 = try privateReader.uint32()
        let check2 = try privateReader.uint32()
        guard check1 == check2 else {
            throw OllamaDeviceKeyError("The Ollama device key is corrupt.")
        }
        let keyType = try privateReader.string()
        guard keyType == Data("ssh-ed25519".utf8) else {
            throw OllamaDeviceKeyError(
                "The Ollama device key is not Ed25519. Run `ollama signin` to regenerate it."
            )
        }
        let publicKey = try privateReader.string()
        let secret = try privateReader.string()
        guard publicKey.count == 32, secret.count == 64 else {
            throw OllamaDeviceKeyError("The Ollama device key has an unexpected shape.")
        }
        return OllamaDeviceKey(
            seed: Data(secret.prefix(32)),
            publicKeyBytes: publicKey,
            publicKeyBlob: publicBlob
        )
    }

    // MARK: - Signing

    /// Returns the URL with `ts` added and the `Authorization` value to send.
    public func signedAuthorization(
        method: String,
        url: URL,
        at date: Date
    ) throws -> (url: URL, authorization: String) {
        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            throw OllamaDeviceKeyError("Invalid Ollama endpoint URL.")
        }
        var items = components.queryItems ?? []
        items.append(URLQueryItem(name: "ts", value: String(Int(date.timeIntervalSince1970))))
        components.queryItems = items
        guard let signedURL = components.url else {
            throw OllamaDeviceKeyError("Invalid Ollama endpoint URL.")
        }

        let path = signedURL.path(percentEncoded: true)
        let normalizedPath = path.isEmpty ? "/" : path
        let query = signedURL.query(percentEncoded: true).map { "?" + $0 } ?? ""
        let payload = Data("\(method),\(normalizedPath)\(query)".utf8)

        let key: Curve25519.Signing.PrivateKey
        do {
            key = try Curve25519.Signing.PrivateKey(rawRepresentation: seed)
        } catch {
            throw OllamaDeviceKeyError("The Ollama device key could not be loaded.")
        }
        let signature = try key.signature(for: payload)

        let blob = Self.sshString(Data("ssh-ed25519".utf8))
            + Self.sshString(publicKeyBytes)
            + Self.sshString(signature)
        let authorization = "\(publicKeyBlob.base64EncodedString()):\(blob.base64EncodedString())"
        return (signedURL, authorization)
    }

    public func signedRequest(_ request: HTTPRequest, at date: Date) throws -> HTTPRequest {
        let signed = try signedAuthorization(method: request.method, url: request.url, at: date)
        var output = request
        output.url = signed.url
        output.headers["Authorization"] = signed.authorization
        return output
    }

    public static func sshString(_ data: Data) -> Data {
        var output = Data()
        var length = UInt32(data.count).bigEndian
        withUnsafeBytes(of: &length) { output.append(contentsOf: $0) }
        output.append(data)
        return output
    }
}

struct ByteReader {
    let data: Data
    var offset = 0

    init(_ data: Data) {
        self.data = data
    }

    mutating func bytes(count: Int) throws -> Data {
        guard count >= 0, offset + count <= data.count else {
            throw OllamaDeviceKeyError("The Ollama device key is truncated.")
        }
        let start = data.index(data.startIndex, offsetBy: offset)
        let end = data.index(start, offsetBy: count)
        offset += count
        return Data(data[start..<end])
    }

    mutating func uint32() throws -> UInt32 {
        let raw = try bytes(count: 4)
        return raw.withUnsafeBytes { $0.loadUnaligned(as: UInt32.self).bigEndian }
    }

    mutating func string() throws -> Data {
        let length = Int(try uint32())
        return try bytes(count: length)
    }
}
