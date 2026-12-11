// SPDX-License-Identifier: Apache-2.0
import Foundation
import CryptoKit
import QuotafulCore

actor StubTransport: HTTPTransport {
    private var responses: [HTTPResponse]
    private var recorded: [HTTPRequest] = []

    init(_ responses: [HTTPResponse]) {
        self.responses = responses
    }

    func send(_ request: HTTPRequest) async throws -> HTTPResponse {
        recorded.append(request)
        guard !responses.isEmpty else {
            return HTTPResponse(status: 500, body: Data())
        }
        return responses.removeFirst()
    }

    func requests() -> [HTTPRequest] { recorded }
}

func makeEnvironment(
    files: [String: String] = [:],
    environment: [String: String] = [:]
) -> CredentialEnvironment {
    let root = FileManager.default.temporaryDirectory
        .appendingPathComponent("quotaful-checks-\(UUID().uuidString)", isDirectory: true)
    try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    for (relative, content) in files {
        let url = root.appendingPathComponent(relative)
        try? FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try? Data(content.utf8).write(to: url)
    }
    return CredentialEnvironment(homeDirectory: root, environment: environment)
}

private let clockDate = Date(timeIntervalSince1970: 1_760_000_000)
private let clock: @Sendable () -> Date = { clockDate }

private func claudeConfig(_ acquisition: AcquisitionType = .api) -> ProviderConfig {
    ProviderConfig(id: "claude-teams", kind: .claudeTeams, acquisition: .init(type: acquisition))
}

private func googleConfig() -> ProviderConfig {
    ProviderConfig(id: "google-ai", kind: .googleAI)
}

private func ollamaConfig() -> ProviderConfig {
    ProviderConfig(id: "ollama-cloud", kind: .ollamaCloud)
}

private func claudeEnvironment() -> CredentialEnvironment {
    makeEnvironment(
        files: [
            ".claude/.credentials.json":
                #"{"claudeAiOauth":{"accessToken":"ambient-token","expiresAt":9999999999999}}"#
        ]
    )
}

private func googleEnvironment() -> CredentialEnvironment {
    makeEnvironment(
        files: [
            ".gemini/oauth_creds.json":
                #"{"access_token":"ambient-token","expiry_date":9999999999999}"#
        ],
        environment: ["GOOGLE_CLOUD_PROJECT": "test-project"]
    )
}

private func ollamaEnvironment() -> CredentialEnvironment {
    makeEnvironment(environment: ["OLLAMA_API_KEY": "ambient-key"])
}

private func json(_ string: String) -> Data {
    Data(string.utf8)
}

func runProviderChecks() async {
    // MARK: Claude, limits shape

    do {
        let transport = StubTransport([
            HTTPResponse(
                status: 200,
                body: json(
                    #"""
                    {
                      "limits": [
                        {"kind":"session","percent":18,"resets_at":"2026-12-05T18:00:00Z"},
                        {"kind":"weekly_all","percent":55},
                        {"kind":"weekly_scoped","percent":30,
                         "scope":{"model":{"display_name":"Opus 4"}}}
                      ]
                    }
                    """#
                )
            )
        ])
        let provider = ClaudeTeamsProvider(
            config: claudeConfig(),
            transport: transport,
            environment: claudeEnvironment(),
            clock: clock
        )
        let snapshot = await provider.snapshot()
        check(snapshot.isAvailable, "claude limits shape is available")
        checkEqual(snapshot.windows.count, 3, "claude limits produce three windows")
        if snapshot.windows.count == 3 {
            checkEqual(snapshot.windows[0].id, "5h", "claude session window id")
            checkEqual(snapshot.windows[0].remaining, 82, "claude session remaining")
            checkEqual(snapshot.windows[1].id, "weekly", "claude weekly window id")
            checkEqual(snapshot.windows[2].id, "weekly-opus-4", "claude scoped window id")
            checkEqual(snapshot.windows[2].label, "Weekly window — Opus 4", "claude scoped label")
        }
        let requests = await transport.requests()
        checkEqual(requests.count, 1, "claude issued one request")
        checkEqual(
            requests[0].headers["anthropic-beta"],
            "oauth-2025-04-20",
            "claude sends the beta header"
        )
        check(
            requests[0].headers["Authorization"]?.hasPrefix("Bearer ") == true,
            "claude sends a bearer token"
        )
    }

    // MARK: Claude, legacy shape

    do {
        let transport = StubTransport([
            HTTPResponse(
                status: 200,
                body: json(
                    #"{"five_hour":{"utilization":18},"seven_day":{"utilization":55}}"#
                )
            )
        ])
        let provider = ClaudeTeamsProvider(
            config: claudeConfig(),
            transport: transport,
            environment: claudeEnvironment(),
            clock: clock
        )
        let snapshot = await provider.snapshot()
        checkEqual(snapshot.windows.count, 2, "claude legacy produces two windows")
        checkEqual(snapshot.windows[1].remaining, 45, "claude legacy weekly remaining")
    }

    // MARK: Claude failures

    do {
        let provider = ClaudeTeamsProvider(
            config: claudeConfig(),
            transport: StubTransport([]),
            environment: makeEnvironment(),
            clock: clock
        )
        let snapshot = await provider.snapshot()
        check(!snapshot.isAvailable, "claude without credential is unavailable")
        check(
            snapshot.unavailableReason?.contains("claude") == true,
            "claude missing credential reason names the command"
        )
    }

    do {
        let transport = StubTransport([
            HTTPResponse(status: 401, body: Data())
        ])
        let provider = ClaudeTeamsProvider(
            config: claudeConfig(),
            transport: transport,
            environment: claudeEnvironment(),
            clock: clock
        )
        let snapshot = await provider.snapshot()
        check(
            snapshot.unavailableReason?.contains("Run `claude`") == true,
            "claude 401 asks to sign in"
        )
    }

    do {
        let transport = StubTransport([
            HTTPResponse(
                status: 429,
                headers: ["retry-after": "120"],
                body: Data()
            )
        ])
        let provider = ClaudeTeamsProvider(
            config: claudeConfig(),
            transport: transport,
            environment: claudeEnvironment(),
            clock: clock
        )
        let snapshot = await provider.snapshot()
        check(
            snapshot.unavailableReason?.contains("120") == true,
            "claude 429 honours Retry-After"
        )
    }

    // MARK: Google

    do {
        let transport = StubTransport([
            HTTPResponse(
                status: 200,
                body: json(
                    #"{"buckets":[{"modelId":"gemini-2.5-pro","remainingFraction":0.4,"resetTime":"2026-12-05T18:00:00Z"}]}"#
                )
            )
        ])
        let provider = GoogleAIProvider(
            config: googleConfig(),
            transport: transport,
            environment: googleEnvironment(),
            clock: clock
        )
        let snapshot = await provider.snapshot()
        check(snapshot.isAvailable, "google snapshot is available")
        checkEqual(snapshot.windows.count, 1, "google produces one window")
        checkEqual(snapshot.windows[0].used, 60, "google maps remaining fraction to used")
        checkEqual(snapshot.windows[0].id, "gemini-2-5-pro", "google window id is slugged")
        let requests = await transport.requests()
        checkEqual(requests[0].method, "POST", "google uses POST")
        let body = String(decoding: requests[0].body ?? Data(), as: UTF8.self)
        check(body.contains("test-project"), "google sends the resolved project")
    }

    do {
        let provider = GoogleAIProvider(
            config: googleConfig(),
            transport: StubTransport([]),
            environment: makeEnvironment(
                files: [".gemini/oauth_creds.json": #"{"access_token":"t"}"#]
            ),
            clock: clock
        )
        let snapshot = await provider.snapshot()
        check(
            snapshot.unavailableReason?.contains("GOOGLE_CLOUD_PROJECT") == true,
            "google without project is explicit"
        )
    }

    // MARK: Ollama, legacy allowances

    do {
        let transport = StubTransport([
            HTTPResponse(
                status: 200,
                body: json(
                    #"{"included":{"session":{"remaining_percent":88},"weekly":{"remaining_percent":45}}}"#
                )
            )
        ])
        let provider = OllamaCloudProvider(
            config: ollamaConfig(),
            transport: transport,
            environment: ollamaEnvironment(),
            clock: clock
        )
        let snapshot = await provider.snapshot()
        checkEqual(snapshot.windows.count, 2, "ollama legacy produces two windows")
        checkEqual(snapshot.windows[0].used, 12, "ollama session used")
        checkEqual(snapshot.windows[1].used, 55, "ollama weekly used")
        let requests = await transport.requests()
        checkEqual(
            requests[0].headers["Authorization"],
            "Bearer ambient-key",
            "ollama uses the ambient bearer key"
        )
    }

    // MARK: Ollama, credit balance

    do {
        let transport = StubTransport([
            HTTPResponse(
                status: 200,
                body: json(
                    #"{"included":{"balance_usd":12.5,"allowance_usd":50,"period":{"until":"2027-01-01T00:00:00Z"}}}"#
                )
            )
        ])
        let provider = OllamaCloudProvider(
            config: ollamaConfig(),
            transport: transport,
            environment: ollamaEnvironment(),
            clock: clock
        )
        let snapshot = await provider.snapshot()
        checkEqual(snapshot.windows.count, 1, "ollama credit produces one window")
        checkEqual(snapshot.windows[0].unit, "USD", "ollama credit unit")
        checkEqual(snapshot.windows[0].limit, 50, "ollama credit limit")
        checkEqual(snapshot.windows[0].used, 37.5, "ollama credit used")
    }

    do {
        let provider = OllamaCloudProvider(
            config: ollamaConfig(),
            transport: StubTransport([]),
            environment: makeEnvironment(),
            clock: clock
        )
        let snapshot = await provider.snapshot()
        check(
            snapshot.unavailableReason?.contains("OLLAMA_API_KEY") == true,
            "ollama without credential names the variable and signin"
        )
    }

    // MARK: Manual and unsupported strategies

    do {
        let window = QuotaWindow(id: "m", label: "Manual", used: 20, limit: 100, unit: "%")
        let config = ProviderConfig(
            id: "manual",
            kind: .ollamaCloud,
            acquisition: .init(type: .manual),
            manualWindows: [window]
        )
        let provider = OllamaCloudProvider(
            config: config,
            transport: StubTransport([]),
            environment: makeEnvironment(),
            clock: clock
        )
        let snapshot = await provider.snapshot()
        checkEqual(snapshot.windows, [window], "manual acquisition surfaces the configured window")
    }

    do {
        let provider = ClaudeTeamsProvider(
            config: claudeConfig(.localLog),
            transport: StubTransport([]),
            environment: claudeEnvironment(),
            clock: clock
        )
        let snapshot = await provider.snapshot()
        check(
            snapshot.unavailableReason?.contains("OAuth usage endpoint") == true,
            "unsupported strategy is refused with a direction"
        )
    }

    await runCoordinatorChecks()

    // MARK: Ollama device key

    do {
        let pem = makeOpenSSHPrivateKey()
        let key: OllamaDeviceKey
        do {
            key = try OllamaDeviceKey.parse(pem: Data(pem.pem.utf8))
            check(true, "device key parses")
        } catch {
            check(false, "device key parses: \(error)")
            return
        }

        let base = URL(string: "https://ollama.com/api/balance?x=1")
        guard let base else {
            check(false, "device key test URL")
            return
        }
        do {
            let signed = try key.signedAuthorization(method: "GET", url: base, at: clockDate)
            check(
                signed.url.query(percentEncoded: true)?.contains("ts=") == true,
                "device key adds ts to the query"
            )
            check(
                !signed.authorization.hasPrefix("Bearer"),
                "device key authorization has no Bearer prefix"
            )
            let parts = signed.authorization.split(separator: ":", maxSplits: 1)
            checkEqual(parts.count, 2, "device key authorization has the public:signature shape")

            if parts.count == 2, let blob = Data(base64Encoded: String(parts[1])) {
                var offset = 0
                let algorithm = readSSHString(blob, &offset)
                let publicBytes = readSSHString(blob, &offset)
                let signature = readSSHString(blob, &offset)
                checkEqual(
                    algorithm.map { String(decoding: $0, as: UTF8.self) },
                    "ssh-ed25519",
                    "device key blob names the algorithm"
                )

                let path = signed.url.path(percentEncoded: true)
                let query = signed.url.query(percentEncoded: true).map { "?" + $0 } ?? ""
                let payload = Data("GET,\(path)\(query)".utf8)
                if let publicBytes, let signature {
                    let publicKey = try? Curve25519.Signing.PublicKey(rawRepresentation: publicBytes)
                    check(
                        publicKey?.isValidSignature(signature, for: payload) == true,
                        "device key signature verifies"
                    )
                } else {
                    check(false, "device key blob is complete")
                }
            } else {
                check(false, "device key signature blob decodes")
            }
        } catch {
            check(false, "device key signing: \(error)")
        }
    }

    do {
        let encrypted = makeOpenSSHPrivateKey(cipher: "aes256-ctr")
        do {
            _ = try OllamaDeviceKey.parse(pem: Data(encrypted.pem.utf8))
            check(false, "encrypted device key is refused")
        } catch let error as OllamaDeviceKeyError {
            check(
                error.message.contains("encrypted"),
                "encrypted device key is refused with a reason"
            )
        } catch {
            check(false, "encrypted device key raised an unexpected error")
        }
    }
}

private func readSSHString(_ data: Data, _ offset: inout Int) -> Data? {
    guard offset >= 0, offset + 4 <= data.count else { return nil }
    let length = data[offset..<(offset + 4)].reduce(UInt32(0)) { ($0 << 8) | UInt32($1) }
    offset += 4
    guard offset + Int(length) <= data.count else { return nil }
    let value = Data(data[offset..<(offset + Int(length))])
    offset += Int(length)
    return value
}

// MARK: - Refresh coordinator

struct StubCLI: CLIRunning {
    let result: CLIResult?
    func run(binary: String, arguments: [String]) async -> CLIResult? { result }
}

private struct FixedProvider: QuotaProviding {
    let id: String
    let displayName: String
    let symbol: String
    let result: ProviderSnapshot
    var kind: ProviderKind = .ollamaCloud
    func snapshot() async -> ProviderSnapshot { result }
}

private func runCoordinatorChecks() async {
    let window = QuotaWindow(id: "w", label: "W", used: 20, limit: 100, unit: "%")
    let good = ProviderSnapshot.available(
        id: "p", displayName: "P", symbol: "s", windows: [window], producedAt: clockDate
    )
    let bad = ProviderSnapshot.unavailable(
        id: "p", displayName: "P", symbol: "s", reason: "offline", producedAt: clockDate
    )

    let coordinator = RefreshCoordinator()
    let first = await coordinator.refresh([
        FixedProvider(id: "p", displayName: "P", symbol: "s", result: good)
    ])
    checkEqual(first.count, 1, "coordinator returns one state")
    checkEqual(first[0].windows, [window], "coordinator surfaces a fresh snapshot")
    check(!first[0].isStale, "fresh snapshot is not stale")

    let second = await coordinator.refresh([
        FixedProvider(id: "p", displayName: "P", symbol: "s", result: bad)
    ])
    checkEqual(second[0].windows, [window], "failure retains the last good snapshot")
    check(second[0].isStale, "retained snapshot is marked stale")
    checkEqual(second[0].failure, "offline", "failure is reported")

    let third = await coordinator.refresh([
        FixedProvider(id: "q", displayName: "Q", symbol: "t", result: bad)
    ])
    checkNil(third[0].snapshot, "failure before any success has no snapshot")
    check(!third[0].isStale, "no snapshot means nothing stale")

    let mixed = await coordinator.refresh([
        FixedProvider(id: "p", displayName: "P", symbol: "s", result: good),
        FixedProvider(id: "q", displayName: "Q", symbol: "t", result: bad),
    ])
    checkEqual(mixed.count, 2, "one failure does not hide the other provider")
    checkEqual(mixed[0].providerID, "p", "provider order is preserved")
    checkEqual(mixed[1].providerID, "q", "second provider order is preserved")
}

// MARK: - OpenSSH test key construction

private func bigEndian(_ value: UInt32) -> Data {
    var value = value.bigEndian
    return withUnsafeBytes(of: &value) { Data($0) }
}

private func sshString(_ value: Data) -> Data {
    bigEndian(UInt32(value.count)) + value
}

private func sshString(_ value: String) -> Data {
    sshString(Data(value.utf8))
}

private func makeOpenSSHPrivateKey(
    cipher: String = "none"
) -> (pem: String, publicKey: Curve25519.Signing.PublicKey) {
    let key = Curve25519.Signing.PrivateKey()
    let seed = key.rawRepresentation
    let publicKey = key.publicKey.rawRepresentation
    let secret = seed + publicKey

    var privateBody = Data()
    privateBody.append(bigEndian(0x1234_5678))
    privateBody.append(bigEndian(0x1234_5678))
    privateBody.append(sshString("ssh-ed25519"))
    privateBody.append(sshString(publicKey))
    privateBody.append(sshString(secret))
    privateBody.append(sshString(""))
    var padding: UInt8 = 1
    while privateBody.count % 8 != 0 {
        privateBody.append(padding)
        padding += 1
    }

    let publicKeyBlob = sshString("ssh-ed25519") + sshString(publicKey)

    var blob = Data()
    blob.append(Data("openssh-key-v1\u{0}".utf8))
    blob.append(sshString(cipher))
    blob.append(sshString("none"))
    blob.append(sshString(""))
    blob.append(bigEndian(1))
    blob.append(sshString(publicKeyBlob))
    blob.append(sshString(privateBody))

    let base64 = blob.base64EncodedString(options: [.lineLength64Characters])
    let pem = """
    -----BEGIN OPENSSH PRIVATE KEY-----
    \(base64)
    -----END OPENSSH PRIVATE KEY-----
    """
    return (pem, key.publicKey)
}
