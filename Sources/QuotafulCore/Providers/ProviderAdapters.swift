// SPDX-License-Identifier: Apache-2.0
import Foundation

enum ProviderEndpoints {
    static let claudeUsage = URL(string: "https://api.anthropic.com/api/oauth/usage")
    static let googleQuota = URL(
        string: "https://cloudcode-pa.googleapis.com/v1internal:retrieveUserQuota"
    )
    static let ollamaBalance = URL(string: "https://ollama.com/api/balance")
}

enum ProviderSupport {
    static func reason(_ error: Error) -> String {
        if let credential = error as? CredentialError { return credential.message }
        if let deviceKey = error as? OllamaDeviceKeyError { return deviceKey.message }
        return error.localizedDescription
    }

    static func retryAfter(_ response: HTTPResponse) -> TimeInterval? {
        guard
            let value = response.header("Retry-After"),
            let seconds = TimeInterval(value),
            seconds >= 0
        else { return nil }
        return seconds
    }

    static func slug(_ value: String) -> String {
        let lowered = value.lowercased()
        let mapped = lowered.map { character -> Character in
            character.isLetter || character.isNumber ? character : "-"
        }
        let collapsed = String(mapped)
            .split(separator: "-", omittingEmptySubsequences: true)
            .joined(separator: "-")
        return collapsed.isEmpty ? "quota" : collapsed
    }
}

// MARK: - Claude

public struct ClaudeTeamsProvider: QuotaProviding {
    public let config: ProviderConfig
    private let transport: any HTTPTransport
    private let environment: CredentialEnvironment
    private let clock: @Sendable () -> Date
    private let gate = RateGate(minimumInterval: 60)

    public init(
        config: ProviderConfig,
        transport: any HTTPTransport,
        environment: CredentialEnvironment = .live,
        clock: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.config = config
        self.transport = transport
        self.environment = environment
        self.clock = clock
    }

    public var id: String { config.id }
    public var kind: ProviderKind { config.kind }
    public var displayName: String { config.resolvedDisplayName }
    public var symbol: String { config.resolvedSymbol }

    public func snapshot() async -> ProviderSnapshot {
        let now = clock()
        switch config.acquisition.type {
        case .manual:
            return manualSnapshot(from: config, at: now)
        case .api:
            return await fetch(at: now)
        case .cli:
            return unavailable(
                "The Claude CLI exposes no usage command. Set `acquisition.type` to `api`.",
                at: now
            )
        case .localLog:
            return unavailable(
                "Claude usage is read from the OAuth usage endpoint, not from local logs. Set `acquisition.type` to `api`.",
                at: now
            )
        case .webSession:
            return unavailable("Web-session acquisition is not implemented.", at: now)
        }
    }

    private func fetch(at now: Date) async -> ProviderSnapshot {
        let token: String
        do {
            token = try Credentials.claudeAccessToken(environment: environment, now: now)
        } catch {
            return unavailable(ProviderSupport.reason(error), at: now)
        }

        guard await gate.canCall(at: now) else {
            let wait = await gate.waitTime(at: now)
            return unavailable(
                "Rate limit in effect; next attempt in \(Int(wait.rounded(.up))) s.",
                at: now
            )
        }

        guard let url = ProviderEndpoints.claudeUsage else {
            return unavailable("Invalid Claude endpoint.", at: now)
        }
        let request = HTTPRequest(
            method: "GET",
            url: url,
            headers: [
                "Authorization": "Bearer \(token)",
                "anthropic-beta": "oauth-2025-04-20",
                "User-Agent": "claude-code/1.0.0",
                "Accept": "application/json",
            ]
        )
        await gate.recordCall(at: now)

        do {
            let response = try await transport.send(request)
            return await map(response, at: now)
        } catch {
            return unavailable("Claude request failed: \(error.localizedDescription)", at: now)
        }
    }

    /// Official path: `agy usage --json`, no OAuth endpoint and no project.
    private func map(_ response: HTTPResponse, at now: Date) async -> ProviderSnapshot {
        guard (200..<300).contains(response.status) else {
            switch response.status {
            case 401, 403:
                return unavailable(
                    "Claude rejected the ambient token. Run `claude` to sign in.",
                    at: now
                )
            case 429:
                let retry = ProviderSupport.retryAfter(response) ?? 120
                await gate.penalize(until: now.addingTimeInterval(retry))
                return unavailable(
                    "Claude rate limit reached; retry in \(Int(retry.rounded(.up))) s.",
                    at: now
                )
            default:
                return unavailable("Claude returned HTTP \(response.status).", at: now)
            }
        }

        struct Response: Decodable {
            struct Window: Decodable {
                let utilization: Double?
                let resets_at: String?
            }
            struct Limit: Decodable {
                struct Scope: Decodable {
                    struct Model: Decodable { let display_name: String? }
                    let model: Model?
                }
                let kind: String?
                let percent: Double?
                let utilization: Double?
                let resets_at: String?
                let scope: Scope?
            }
            let five_hour: Window?
            let seven_day: Window?
            let limits: [Limit]?
        }

        guard let payload = try? JSONDecoder().decode(Response.self, from: response.body) else {
            return unavailable("Claude returned an unreadable payload.", at: now)
        }

        var windows: [QuotaWindow] = []

        if let limits = payload.limits, !limits.isEmpty {
            for (index, limit) in limits.enumerated() {
                guard let percent = limit.percent ?? limit.utilization else { continue }
                let model = limit.scope?.model?.display_name
                let kind = limit.kind ?? ""
                let id: String
                let label: String
                switch kind {
                case "session":
                    id = "5h"
                    label = "5-hour window"
                case "weekly_all":
                    id = "weekly"
                    label = "Weekly window"
                case "weekly_scoped":
                    let slug = ProviderSupport.slug(model ?? "model-\(index)")
                    id = "weekly-\(slug)"
                    label = "Weekly window — \(model ?? "model")"
                default:
                    id = ProviderSupport.slug(kind.isEmpty ? "window-\(index)" : kind)
                    label = kind.isEmpty ? "Window \(index + 1)" : kind
                }
                windows.append(
                    QuotaWindow(
                        id: id,
                        label: label,
                        used: percent,
                        limit: 100,
                        unit: "%",
                        resetsAt: ISO8601.parse(limit.resets_at)
                    )
                )
            }
        } else {
            if let five = payload.five_hour, let utilization = five.utilization {
                windows.append(
                    QuotaWindow(
                        id: "5h",
                        label: "5-hour window",
                        used: utilization,
                        limit: 100,
                        unit: "%",
                        resetsAt: ISO8601.parse(five.resets_at)
                    )
                )
            }
            if let seven = payload.seven_day, let utilization = seven.utilization {
                windows.append(
                    QuotaWindow(
                        id: "weekly",
                        label: "Weekly window",
                        used: utilization,
                        limit: 100,
                        unit: "%",
                        resetsAt: ISO8601.parse(seven.resets_at)
                    )
                )
            }
        }

        guard !windows.isEmpty else {
            return unavailable("Claude returned no quota window.", at: now)
        }
        return ready(windows, at: now)
    }
}

// MARK: - Google

public struct GoogleAIProvider: QuotaProviding {
    public let config: ProviderConfig
    private let transport: any HTTPTransport
    private let environment: CredentialEnvironment
    private let cliRunner: any CLIRunning
    private let clock: @Sendable () -> Date
    private let gate = RateGate(minimumInterval: 30)

    public init(
        config: ProviderConfig,
        transport: any HTTPTransport,
        environment: CredentialEnvironment = .live,
        cliRunner: any CLIRunning = LocalCLI(),
        clock: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.config = config
        self.transport = transport
        self.environment = environment
        self.cliRunner = cliRunner
        self.clock = clock
    }

    public var id: String { config.id }
    public var kind: ProviderKind { config.kind }
    public var displayName: String { config.resolvedDisplayName }
    public var symbol: String { config.resolvedSymbol }

    public func snapshot() async -> ProviderSnapshot {
        let now = clock()
        switch config.acquisition.type {
        case .manual:
            return manualSnapshot(from: config, at: now)
        case .api:
            return await fetch(at: now)
        case .cli:
            return await fetchViaCLI(at: now)
        case .localLog:
            return unavailable("No local usage log is defined for Google AI.", at: now)
        case .webSession:
            return unavailable("Web-session acquisition is not implemented.", at: now)
        }
    }

    private func fetch(at now: Date) async -> ProviderSnapshot {
        let token: String
        let project: String
        do {
            token = try Credentials.googleAccessToken(environment: environment, now: now)
            project = try Credentials.googleProject(environment: environment)
        } catch {
            return unavailable(ProviderSupport.reason(error), at: now)
        }

        guard await gate.canCall(at: now) else {
            let wait = await gate.waitTime(at: now)
            return unavailable(
                "Rate limit in effect; next attempt in \(Int(wait.rounded(.up))) s.",
                at: now
            )
        }
        guard let url = ProviderEndpoints.googleQuota else {
            return unavailable("Invalid Google endpoint.", at: now)
        }
        let body = try? JSONSerialization.data(withJSONObject: ["project": project])
        let request = HTTPRequest(
            method: "POST",
            url: url,
            headers: [
                "Authorization": "Bearer \(token)",
                "Content-Type": "application/json",
                "Accept": "application/json",
            ],
            body: body
        )
        await gate.recordCall(at: now)

        do {
            let response = try await transport.send(request)
            return await map(response, at: now)
        } catch {
            return unavailable("Google request failed: \(error.localizedDescription)", at: now)
        }
    }

    /// Official path: `agy usage --json`, no OAuth endpoint and no project.
    private func fetchViaCLI(at now: Date) async -> ProviderSnapshot {
        guard
            let result = await cliRunner.run(
                binary: ProviderCLI.binary(for: .googleAI),
                arguments: ["usage", "--json"]
            )
        else {
            return unavailable(
                "The `agy` CLI was not found or did not answer. Run `agy login`.",
                at: now
            )
        }
        guard result.succeeded else {
            return unavailable(
                "`agy usage` failed (status \(result.status)). Run `agy login`.",
                at: now
            )
        }

        struct Response: Decodable {
            struct Command: Decodable { let data: Payload? }
            struct Payload: Decodable { let groups: [Group]? }
            struct Group: Decodable {
                let name: String?
                let buckets: [Bucket]?
            }
            struct Bucket: Decodable {
                let id: String?
                let name: String?
                let window: String?
                let remaining_fraction: Double?
                let reset_time: String?
            }
            let status: String?
            let command: Command?
        }

        guard
            let payload = try? JSONDecoder().decode(
                Response.self,
                from: Data(result.stdout.utf8)
            ),
            (payload.status ?? "SUCCESS").uppercased() == "SUCCESS"
        else {
            return unavailable("`agy usage` returned an unreadable payload.", at: now)
        }

        var windows: [QuotaWindow] = []
        for group in payload.command?.data?.groups ?? [] {
            for bucket in group.buckets ?? [] {
                guard let remaining = bucket.remaining_fraction else { continue }
                let parts = [group.name, bucket.name ?? bucket.window].compactMap { $0 }
                let label = parts.isEmpty ? "Quota" : parts.joined(separator: " · ")
                windows.append(
                    QuotaWindow(
                        id: bucket.id ?? ProviderSupport.slug(label),
                        label: label,
                        used: (1 - min(1, max(0, remaining))) * 100,
                        limit: 100,
                        unit: "%",
                        resetsAt: ISO8601.parse(bucket.reset_time)
                    )
                )
            }
        }

        guard !windows.isEmpty else {
            return unavailable("`agy usage` reported no quota bucket.", at: now)
        }
        return ready(windows, at: now)
    }

    private func map(_ response: HTTPResponse, at now: Date) async -> ProviderSnapshot {
        guard (200..<300).contains(response.status) else {
            switch response.status {
            case 401, 403:
                return unavailable(
                    "Google rejected the ambient token. Run `gemini` to sign in.",
                    at: now
                )
            case 429:
                let retry = ProviderSupport.retryAfter(response) ?? 60
                await gate.penalize(until: now.addingTimeInterval(retry))
                return unavailable(
                    "Google rate limit reached; retry in \(Int(retry.rounded(.up))) s.",
                    at: now
                )
            default:
                return unavailable("Google returned HTTP \(response.status).", at: now)
            }
        }

        struct Response: Decodable {
            struct Bucket: Decodable {
                let modelId: String?
                let remainingFraction: Double?
                let resetTime: String?
            }
            let buckets: [Bucket]?
        }

        guard let payload = try? JSONDecoder().decode(Response.self, from: response.body) else {
            return unavailable("Google returned an unreadable payload.", at: now)
        }

        var windows: [QuotaWindow] = []
        for (index, bucket) in (payload.buckets ?? []).enumerated() {
            guard let fraction = bucket.remainingFraction else { continue }
            let model = bucket.modelId
            windows.append(
                QuotaWindow(
                    id: ProviderSupport.slug(model ?? "quota-\(index)"),
                    label: model ?? "Quota \(index + 1)",
                    used: (1 - min(1, max(0, fraction))) * 100,
                    limit: 100,
                    unit: "%",
                    resetsAt: ISO8601.parse(bucket.resetTime)
                )
            )
        }

        guard !windows.isEmpty else {
            return unavailable("Google returned no quota bucket.", at: now)
        }
        return ready(windows, at: now)
    }
}

// MARK: - Ollama

public struct OllamaCloudProvider: QuotaProviding {
    public let config: ProviderConfig
    private let transport: any HTTPTransport
    private let environment: CredentialEnvironment
    private let clock: @Sendable () -> Date
    private let sessionKey: String?
    private let storedKey: String?
    private let gate = RateGate(minimumInterval: 6)

    public init(
        config: ProviderConfig,
        transport: any HTTPTransport,
        environment: CredentialEnvironment = .live,
        sessionKey: String? = nil,
        storedKey: String? = nil,
        clock: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.config = config
        self.transport = transport
        self.environment = environment
        self.sessionKey = sessionKey
        self.storedKey = storedKey
        self.clock = clock
    }

    public var id: String { config.id }
    public var kind: ProviderKind { config.kind }
    public var displayName: String { config.resolvedDisplayName }
    public var symbol: String { config.resolvedSymbol }

    public func snapshot() async -> ProviderSnapshot {
        let now = clock()
        switch config.acquisition.type {
        case .manual:
            return manualSnapshot(from: config, at: now)
        case .api:
            return await fetch(at: now)
        case .cli:
            return unavailable(
                "The Ollama CLI exposes no usage command. Use `api` or `manual`.",
                at: now
            )
        case .localLog:
            return unavailable("Ollama Cloud has no local usage log.", at: now)
        case .webSession:
            return unavailable("Web-session acquisition is not implemented.", at: now)
        }
    }

    private func fetch(at now: Date) async -> ProviderSnapshot {
        let authentication: Credentials.OllamaAuthentication
        do {
            authentication = try Credentials.ollamaAuthentication(
                environment: environment,
                sessionKey: sessionKey,
                storedKey: storedKey
            )
        } catch {
            return unavailable(ProviderSupport.reason(error), at: now)
        }

        guard await gate.canCall(at: now) else {
            let wait = await gate.waitTime(at: now)
            return unavailable(
                "Rate limit in effect; next attempt in \(Int(wait.rounded(.up))) s.",
                at: now
            )
        }
        guard let url = ProviderEndpoints.ollamaBalance else {
            return unavailable("Invalid Ollama endpoint.", at: now)
        }

        var request = HTTPRequest(
            method: "GET",
            url: url,
            headers: ["Accept": "application/json"]
        )
        switch authentication {
        case .bearer(let key):
            request.headers["Authorization"] = "Bearer \(key)"
        case .deviceKey(let key):
            do {
                request = try key.signedRequest(request, at: now)
            } catch {
                return unavailable(ProviderSupport.reason(error), at: now)
            }
        }
        await gate.recordCall(at: now)

        do {
            let response = try await transport.send(request)
            return await map(response, at: now)
        } catch {
            return unavailable("Ollama request failed: \(error.localizedDescription)", at: now)
        }
    }

    /// Official path: `agy usage --json`, no OAuth endpoint and no project.
    private func map(_ response: HTTPResponse, at now: Date) async -> ProviderSnapshot {
        guard (200..<300).contains(response.status) else {
            switch response.status {
            case 401, 403:
                return unavailable(
                    "Ollama rejected the credential. Export OLLAMA_API_KEY or run `ollama signin`.",
                    at: now
                )
            case 429:
                let retry = ProviderSupport.retryAfter(response) ?? 60
                await gate.penalize(until: now.addingTimeInterval(retry))
                return unavailable(
                    "Ollama rate limit reached; retry in \(Int(retry.rounded(.up))) s.",
                    at: now
                )
            default:
                return unavailable("Ollama returned HTTP \(response.status).", at: now)
            }
        }

        struct Response: Decodable {
            struct Window: Decodable {
                let remaining_percent: Double?
                let resets_at: String?
            }
            struct Period: Decodable {
                let until: String?
            }
            struct Included: Decodable {
                let session: Window?
                let weekly: Window?
                let balance_usd: Double?
                let allowance_usd: Double?
                let period: Period?
            }
            let included: Included?
        }

        guard let payload = try? JSONDecoder().decode(Response.self, from: response.body),
              let included = payload.included
        else {
            return unavailable("Ollama returned an unreadable payload.", at: now)
        }

        var windows: [QuotaWindow] = []
        if let session = included.session, let remaining = session.remaining_percent {
            windows.append(
                QuotaWindow(
                    id: "session",
                    label: "Session",
                    used: 100 - min(100, max(0, remaining)),
                    limit: 100,
                    unit: "%",
                    resetsAt: ISO8601.parse(session.resets_at)
                )
            )
        }
        if let weekly = included.weekly, let remaining = weekly.remaining_percent {
            windows.append(
                QuotaWindow(
                    id: "weekly",
                    label: "Weekly",
                    used: 100 - min(100, max(0, remaining)),
                    limit: 100,
                    unit: "%",
                    resetsAt: ISO8601.parse(weekly.resets_at)
                )
            )
        }
        if let allowance = included.allowance_usd, let balance = included.balance_usd {
            windows.append(
                QuotaWindow(
                    id: "credits",
                    label: "Credits",
                    used: max(0, allowance - balance),
                    limit: max(0, allowance),
                    unit: "USD",
                    resetsAt: ISO8601.parse(included.period?.until)
                )
            )
        }

        guard !windows.isEmpty else {
            return unavailable("Ollama returned no balance window.", at: now)
        }
        return ready(windows, at: now)
    }
}
