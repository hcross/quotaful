// SPDX-License-Identifier: Apache-2.0
import Foundation
import QuotafulCore

// A dependency-free check runner. XCTest is not shipped with Command Line
// Tools, so `swift test` cannot run on a machine without Xcode. This target
// keeps the same coverage and exits non-zero on failure.

var checkCount = 0
var failures: [String] = []

func check(_ condition: Bool, _ message: String, line: UInt = #line) {
    checkCount += 1
    if !condition { failures.append("\(message) (line \(line))") }
}

func checkEqual<T: Equatable>(_ actual: T, _ expected: T, _ message: String, line: UInt = #line) {
    checkCount += 1
    if actual != expected {
        failures.append("\(message): expected \(expected), got \(actual) (line \(line))")
    }
}

func checkNear(_ actual: Double, _ expected: Double, _ message: String, line: UInt = #line) {
    checkCount += 1
    if abs(actual - expected) > 0.0001 {
        failures.append("\(message): expected \(expected), got \(actual) (line \(line))")
    }
}

func checkNil<T>(_ value: T?, _ message: String, line: UInt = #line) {
    checkCount += 1
    if value != nil { failures.append("\(message): expected nil, got \(String(describing: value)) (line \(line))") }
}

func checkNotNil<T>(_ value: T?, _ message: String, line: UInt = #line) {
    checkCount += 1
    if value == nil { failures.append("\(message): expected a value (line \(line))") }
}

func checkThrows<T>(
    _ message: String,
    path: String? = nil,
    line: UInt = #line,
    _ body: () throws -> T
) {
    checkCount += 1
    do {
        _ = try body()
        failures.append("\(message): expected an error (line \(line))")
    } catch let error as ConfigError {
        if let path, error.path != path {
            failures.append("\(message): expected path \(path), got \(error.path) (line \(line))")
        }
    } catch {
        failures.append("\(message): unexpected error \(error) (line \(line))")
    }
}

func decode(_ json: String) throws -> AppConfig {
    try ConfigStore.decode(Data(json.utf8))
}

let now = Date(timeIntervalSince1970: 1_000_000)

// MARK: - Quota window

do {
    let window = QuotaWindow(id: "5h", label: "5-hour", used: 38, limit: 100, unit: "%")
    checkEqual(window.remaining, 62, "remaining is limit minus used")
    checkNear(window.remainingFraction!, 0.62, "remaining fraction")
}

do {
    let window = QuotaWindow(id: "5h", label: "5-hour", used: 120, limit: 100, unit: "%")
    checkEqual(window.remaining, 0, "over-consumption clamps at zero")
    checkNear(window.remainingFraction!, 0, "over-consumption fraction is zero")
}

do {
    let window = QuotaWindow(id: "x", label: "X", used: 1, limit: 0, unit: "%")
    checkNil(window.remainingFraction, "zero limit is unknown")
}

do {
    let window = QuotaWindow(
        id: "5h", label: "5-hour", used: 18, limit: 100, unit: "%",
        resetsAt: now.addingTimeInterval(-1)
    )
    check(window.isPendingReset(at: now), "past reset is pending")
    checkNil(window.knownFraction(at: now), "pending reset has no known fraction")
}

do {
    let window = QuotaWindow(
        id: "5h", label: "5-hour", used: 18, limit: 100, unit: "%",
        resetsAt: now.addingTimeInterval(3_600)
    )
    check(!window.isPendingReset(at: now), "future reset is not pending")
    checkNear(window.knownFraction(at: now)!, 0.82, "future reset keeps its fraction")
}

// MARK: - Aggregation

do {
    let windows = [
        QuotaWindow(id: "a", label: "a", used: 82, limit: 100, unit: "%"),
        QuotaWindow(id: "b", label: "b", used: 76, limit: 100, unit: "%"),
        QuotaWindow(id: "c", label: "c", used: 45, limit: 100, unit: "%"),
    ]
    checkNear(QuotaAggregation.meanFraction(of: windows, at: now)!, 0.3233, "mean of 18/24/55")
}

do {
    let windows = [
        QuotaWindow(id: "a", label: "a", used: 60, limit: 100, unit: "%"),
        QuotaWindow(id: "b", label: "b", used: 40, limit: 100, unit: "%"),
        QuotaWindow(id: "c", label: "c", used: 1, limit: 0, unit: "%"),
    ]
    checkNear(QuotaAggregation.meanFraction(of: windows, at: now)!, 0.50, "unknown excluded from count")
}

do {
    let windows = [
        QuotaWindow(id: "monthly", label: "monthly", used: 20, limit: 100, unit: "%"),
        QuotaWindow(id: "5h", label: "5h", used: 85, limit: 100, unit: "%"),
        QuotaWindow(id: "other", label: "other", used: 60, limit: 100, unit: "%"),
    ]
    checkNear(QuotaAggregation.meanFraction(of: windows, at: now)!, 0.45, "aggregation is per window")
}

checkNil(QuotaAggregation.meanFraction(of: [], at: now), "no windows means no value")
checkNil(
    QuotaAggregation.meanFraction(
        of: [QuotaWindow(id: "x", label: "x", used: 1, limit: 0, unit: "%")],
        at: now
    ),
    "only unknown windows means no value"
)

// MARK: - Snapshot invariant

do {
    let snapshot = ProviderSnapshot.available(
        id: "x", displayName: "X", symbol: "s", windows: []
    )
    check(!snapshot.isAvailable, "empty windows becomes unavailable")
    checkNotNil(snapshot.unavailableReason, "empty windows carries a reason")
    check(snapshot.windows.isEmpty, "unavailable snapshot has no window")
}

do {
    let window = QuotaWindow(id: "a", label: "a", used: 10, limit: 100, unit: "%")
    let snapshot = ProviderSnapshot.available(
        id: "x", displayName: "X", symbol: "s", windows: [window]
    )
    check(snapshot.isAvailable, "available snapshot is available")
    checkEqual(snapshot.windows, [window], "available snapshot carries its windows")
}

// MARK: - Threshold resolution

do {
    var overridden = QuotaWindow(id: "a", label: "a", used: 1, limit: 100, unit: "%")
    overridden.alertThreshold = 0.05
    let provider = ProviderConfig(id: "p", kind: .claudeTeams, alertThreshold: 0.20)
    checkNear(AlertThreshold.resolve(window: overridden, provider: provider), 0.05, "window overrides provider")
}

do {
    let window = QuotaWindow(id: "a", label: "a", used: 1, limit: 100, unit: "%")
    let provider = ProviderConfig(id: "p", kind: .claudeTeams, alertThreshold: 0.10)
    checkNear(AlertThreshold.resolve(window: window, provider: provider), 0.10, "provider overrides default")
    let plain = ProviderConfig(id: "p", kind: .claudeTeams)
    checkNear(AlertThreshold.resolve(window: window, provider: plain), 0.20, "default applies")
}

// MARK: - Configuration decoding

do {
    let config = try decode("{}")
    checkEqual(config.displayMode, .focus, "empty object defaults the display mode")
    checkEqual(config.refreshIntervalSeconds, 300, "empty object defaults the interval")
    checkEqual(config.providers.count, 3, "empty object defaults three providers")
    checkEqual(config.icons.count, 3, "empty object defaults one icon per provider")
}

do {
    let config = try decode(#"{"providers":[{"id":"x","kind":"claude-teams"}],"icons":[]}"#)
    let provider = config.providers[0]
    checkEqual(provider.id, "x", "minimal provider id")
    check(provider.enabled, "minimal provider is enabled")
    checkEqual(provider.acquisition.type, .api, "minimal provider defaults to api")
    checkNil(provider.alertThreshold, "minimal provider has no threshold")
    check(provider.manualWindows.isEmpty, "minimal provider has no manual window")
}

do {
    let config = try decode(
        #"{"future":true,"providers":[{"id":"x","kind":"claude-teams","apiKey":"secret"}],"icons":[]}"#
    )
    checkEqual(config.providers.count, 1, "unknown keys are ignored")
}

checkThrows(
    "duplicate identifier fails",
    path: "providers[1].id"
) { try decode(#"{"providers":[{"id":"x","kind":"claude-teams"},{"id":"x","kind":"google-ai"}],"icons":[]}"#) }

checkThrows("unknown kind fails") {
    try decode(#"{"providers":[{"id":"x","kind":"acme"}],"icons":[]}"#)
}

checkThrows("invalid display mode fails") {
    try decode(#"{"displayMode":"grid"}"#)
}

do {
    let config = try decode(#"{"refreshIntervalSeconds":5}"#)
    checkEqual(config.refreshIntervalSeconds, 30, "interval below 30 is clamped")
}

checkThrows(
    "threshold out of range fails",
    path: "providers[0].alertThreshold"
) { try decode(#"{"providers":[{"id":"x","kind":"claude-teams","alertThreshold":1.5}],"icons":[]}"#) }

checkThrows(
    "icon slot on unknown provider fails",
    path: "icons[0].provider"
) { try decode(#"{"providers":[{"id":"x","kind":"claude-teams"}],"icons":[{"target":"provider","provider":"missing"}]}"#) }

checkThrows(
    "icon slot on disabled provider fails",
    path: "icons[0].provider"
) { try decode(#"{"providers":[{"id":"x","kind":"claude-teams","enabled":false}],"icons":[{"target":"provider","provider":"x"}]}"#) }

do {
    let config = try decode(#"{"icons":[{"target":"window","provider":"claude-teams","window":"weekly"}]}"#)
    checkEqual(
        config.icons,
        [.window(provider: "claude-teams", window: "weekly")],
        "window slot decodes"
    )
}

checkThrows("malformed JSON fails") { try decode("{") }

do {
    let original = AppConfig(displayMode: .multi, refreshIntervalSeconds: 120)
    let data = try ConfigStore.encode(original)
    let decoded = try ConfigStore.decode(data)
    checkEqual(decoded, original, "configuration round-trips")
}

do {
    let json = #"""
    {
      "providers": [
        {
          "id": "claude-teams",
          "kind": "claude-teams",
          "acquisition": { "type": "manual" },
          "manualWindows": [
            {
              "id": "5h",
              "label": "5-hour window",
              "used": 38,
              "limit": 100,
              "unit": "%",
              "resetsAt": "2026-12-05T18:00:00Z"
            }
          ]
        }
      ],
      "icons": []
    }
    """#
    let config = try decode(json)
    let window = config.providers[0].manualWindows[0]
    checkEqual(window.used, 38, "manual window used")
    checkEqual(window.remaining, 62, "manual window remaining")
    checkNotNil(window.resetsAt, "manual window reset instant")
}

// MARK: - Display basis

do {
    let window = QuotaWindow(id: "a", label: "a", used: 82, limit: 100, unit: "%")
    checkNear(window.usedFraction!, 0.82, "used fraction")
    checkNear(window.knownUsedFraction(at: now)!, 0.82, "used fraction is known")
    checkNear(window.fraction(for: .used, at: now)!, 0.82, "fraction for used basis")
    checkNear(window.fraction(for: .remaining, at: now)!, 0.18, "fraction for remaining basis")
}

do {
    let windows = [
        QuotaWindow(id: "a", label: "a", used: 82, limit: 100, unit: "%"),
        QuotaWindow(id: "b", label: "b", used: 76, limit: 100, unit: "%"),
        QuotaWindow(id: "c", label: "c", used: 45, limit: 100, unit: "%"),
    ]
    checkNear(
        QuotaAggregation.meanFraction(of: windows, basis: .used, at: now)!,
        0.6767,
        "mean of used fractions"
    )
    checkNear(
        QuotaAggregation.meanFraction(of: windows, basis: .remaining, at: now)!,
        0.3233,
        "mean of remaining fractions"
    )
}

do {
    let window = QuotaWindow(
        id: "a", label: "a", used: 50, limit: 100, unit: "%",
        resetsAt: now.addingTimeInterval(-1)
    )
    checkNil(window.fraction(for: .used, at: now), "pending reset has no used fraction")
}

do {
    let config = try decode("{}")
    checkEqual(config.displayBasis, .remaining, "display basis defaults to remaining")
    let used = try decode(#"{"displayBasis":"used"}"#)
    checkEqual(used.displayBasis, .used, "used display basis decodes")
}

checkThrows("invalid display basis fails") {
    try decode(#"{"displayBasis":"both"}"#)
}

// MARK: - Authentication

do {
    let env = makeEnvironment(
        files: [".claude/.credentials.json": #"{"claudeAiOauth":{"accessToken":"t"}}"#]
    )
    checkEqual(
        AuthenticationInspector.source(for: .claudeTeams, environment: env),
        .claudeFile,
        "claude file is detected"
    )
    checkEqual(
        AuthenticationInspector.source(for: .claudeTeams, environment: makeEnvironment()),
        .missing,
        "claude without credential is missing"
    )
}

do {
    let env = makeEnvironment(
        files: [".gemini/oauth_creds.json": #"{"access_token":"t"}"#]
    )
    checkEqual(
        AuthenticationInspector.source(for: .googleAI, environment: env),
        .geminiFile,
        "gemini file is detected"
    )
}

do {
    let env = makeEnvironment(environment: ["OLLAMA_API_KEY": "k"])
    checkEqual(
        AuthenticationInspector.source(for: .ollamaCloud, environment: env, sessionKey: "s"),
        .ollamaSessionKey,
        "session key wins"
    )
    checkEqual(
        AuthenticationInspector.source(for: .ollamaCloud, environment: env, storedKeyExists: true),
        .ollamaEnvironment,
        "environment precedes the stored key"
    )
    checkEqual(
        AuthenticationInspector.source(for: .ollamaCloud, environment: env),
        .ollamaEnvironment,
        "environment key is detected"
    )
    checkEqual(
        AuthenticationInspector.source(for: .ollamaCloud, environment: makeEnvironment()),
        .missing,
        "no ollama credential is missing"
    )
}

check(ProviderCLI.loginCommand(for: .claudeTeams) == "claude", "claude login command")
check(ProviderCLI.loginCommand(for: .googleAI) == "agy login", "google login command")
checkNil(ProviderCLI.loginCommand(for: .ollamaCloud), "ollama has no login command")

do {
    let json = #"{"status":"SUCCESS","command":{"data":{"groups":[{"name":"Gemini Models","buckets":[{"id":"gemini-weekly","name":"Weekly Limit Remaining","window":"weekly","remaining_fraction":0.72,"reset_time":"2026-12-13T08:06:21Z"},{"id":"gemini-5h","name":"Five Hour Limit Remaining","window":"5h","remaining_fraction":0.94,"reset_time":"2026-12-11T13:58:11Z"}]}]}}}"#
    let provider = GoogleAIProvider(
        config: ProviderConfig(
            id: "google-ai",
            kind: .googleAI,
            acquisition: AcquisitionStrategy(type: .cli)
        ),
        transport: StubTransport([]),
        environment: makeEnvironment(),
        cliRunner: StubCLI(result: CLIResult(status: 0, stdout: json, stderr: "")),
        clock: { now }
    )
    let snapshot = await provider.snapshot()
    checkEqual(snapshot.windows.count, 2, "agy usage produces two windows")
    checkEqual(snapshot.windows[0].id, "gemini-weekly", "agy bucket id")
    checkNear(snapshot.windows[0].used, 28, "agy weekly used")
    checkEqual(
        snapshot.windows[0].label,
        "Gemini Models · Weekly Limit Remaining",
        "agy bucket label"
    )
}

do {
    let provider = GoogleAIProvider(
        config: ProviderConfig(
            id: "google-ai",
            kind: .googleAI,
            acquisition: AcquisitionStrategy(type: .cli)
        ),
        transport: StubTransport([]),
        environment: makeEnvironment(),
        cliRunner: StubCLI(result: nil),
        clock: { now }
    )
    let snapshot = await provider.snapshot()
    check(
        snapshot.unavailableReason?.contains("agy") == true,
        "missing agy is reported explicitly"
    )
}

// MARK: - Display mode

do {
    let legacy = try decode(#"{"displayMode":"text"}"#)
    checkEqual(legacy.displayMode, .focus, "legacy text mode maps to focus")
    let multi = try decode(#"{"displayMode":"multi"}"#)
    checkEqual(multi.displayMode, .multi, "multi mode decodes")
    checkEqual(DisplayMode.allCases.count, 2, "only focus and multi remain")
}

checkThrows("invalid display mode fails") {
    try decode(#"{"displayMode":"grid"}"#)
}

// MARK: - Focus rule

do {
    let windows = [
        QuotaWindow(id: "a", label: "a", used: 38, limit: 100, unit: "%"),
        QuotaWindow(id: "b", label: "b", used: 59, limit: 100, unit: "%"),
        QuotaWindow(id: "c", label: "c", used: 12, limit: 100, unit: "%"),
    ]
    checkNear(
        QuotaAggregation.focusFraction(of: windows, basis: .remaining, at: now)!,
        0.88,
        "focus takes the highest remaining"
    )
    checkNear(
        QuotaAggregation.focusFraction(of: windows, basis: .used, at: now)!,
        0.12,
        "focus takes the lowest used"
    )
}

do {
    let windows = [
        QuotaWindow(id: "a", label: "a", used: 60, limit: 100, unit: "%"),
        QuotaWindow(id: "b", label: "b", used: 1, limit: 0, unit: "%"),
    ]
    checkNear(
        QuotaAggregation.focusFraction(of: windows, basis: .remaining, at: now)!,
        0.40,
        "focus excludes unknown fractions"
    )
    checkNil(
        QuotaAggregation.focusFraction(of: [], basis: .remaining, at: now),
        "focus is absent without windows"
    )
}

do {
    let config = try decode("{}")
    check(config.innerGauge, "inner gauge defaults to true")
    let off = try decode(#"{"innerGauge":false}"#)
    check(!off.innerGauge, "inner gauge can be disabled")
}

do {
    let config = try decode("{}")
    check(!config.showPercentage, "percentage is hidden by default")
    let shown = try decode(#"{"showPercentage":true}"#)
    check(shown.showPercentage, "percentage can be shown")
}

checkThrows("invalid showPercentage fails") {
    try decode(#"{"showPercentage":"yes"}"#)
}

checkThrows("invalid inner gauge fails") {
    try decode(#"{"innerGauge":"yes"}"#)
}

await runProviderChecks()

// MARK: - Report

if failures.isEmpty {
    print("OK — \(checkCount) checks passed")
    exit(0)
} else {
    for failure in failures {
        print("FAIL — \(failure)")
    }
    print("\(failures.count) failure(s) out of \(checkCount) checks")
    exit(1)
}
