// SPDX-License-Identifier: Apache-2.0
import Foundation
import AppKit
import QuotafulCore

@MainActor
final class AppStore: ObservableObject {
    @Published private(set) var config: AppConfig = .default
    @Published private(set) var states: [ProviderState] = []
    @Published private(set) var lastRefresh: Date?
    @Published private(set) var isRefreshing = false
    @Published private(set) var configError: String?
    @Published private(set) var language: Language = .system()
    @Published private(set) var ollamaSessionKey: String?

    private let coordinator = RefreshCoordinator()
    private let transport = URLSessionTransport()
    private var providers: [any QuotaProviding] = []
    private var loop: Task<Void, Never>?

    init() {
        load(initial: true)
    }

    // MARK: - Derived state

    var focusFraction: Double? {
        QuotaAggregation.focusFraction(
            of: states.flatMap(\.windows),
            basis: config.displayBasis
        )
    }

    var focusRemainingFraction: Double? {
        guard let focus = focusFraction else { return nil }
        return config.displayBasis == .remaining ? focus : 1 - focus
    }

    var hasAnyProvider: Bool {
        !states.isEmpty
    }

    var chips: [StatusChip] {
        config.icons.enumerated().map { index, slot in
            let state = states.first { $0.providerID == slot.providerID }
            let symbol = state?.symbol ?? "questionmark"
            let name = state?.displayName ?? slot.providerID
            switch slot {
            case .provider:
                let weekly = state?.weeklyWindow?.fraction(for: config.displayBasis)
                let rims = state?.otherWindows
                    .prefix(2)
                    .compactMap { $0.fraction(for: config.displayBasis) } ?? []
                return StatusChip(
                    id: index,
                    symbol: symbol,
                    name: name,
                    fraction: weekly ?? state?.meanFraction(basis: config.displayBasis),
                    kind: state?.kind,
                    failure: state?.failure,
                    rimFractions: Array(rims),
                    innerFraction: state?.fiveHourWindow?.fraction(for: config.displayBasis)
                )
            case .window(_, let windowID):
                let window = state?.windows.first { $0.id == windowID }
                return StatusChip(
                    id: index,
                    symbol: symbol,
                    name: "\(name) — \(window?.label ?? windowID)",
                    fraction: window?.fraction(for: config.displayBasis),
                    kind: state?.kind,
                    failure: state?.failure,
                    rimFractions: []
                )
            }
        }
    }

    // MARK: - Actions

    func refresh() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }
        states = await coordinator.refresh(providers)
        lastRefresh = Date()
    }

    func reloadConfig() {
        load(initial: false)
        Task { await refresh() }
    }

    func saveConfig(_ updated: AppConfig) -> String? {
        do {
            try updated.validate()
            try ConfigStore.save(updated)
            config = updated
            configError = nil
            rebuildProviders()
            startLoop()
            Task { await refresh() }
            return nil
        } catch {
            return ConfigError.wrapping(error).errorDescription
        }
    }

    func authenticationSource(for kind: ProviderKind) -> AuthenticationSource {
        AuthenticationInspector.source(
            for: kind,
            environment: .live,
            sessionKey: ollamaSessionKey,
            storedKeyExists: SecretsStore.hasOllamaKey()
        )
    }

    func startCLILogin(for kind: ProviderKind) -> Bool {
        guard CLILogin.isInstalled(kind) else { return false }
        CLILogin.launch(kind)
        return true
    }

    func openOllamaKeys() {
        CLILogin.openOllamaKeys()
    }

    func applyOllamaKey(_ key: String, remember: Bool) {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        ollamaSessionKey = trimmed.isEmpty ? nil : trimmed
        if remember && !trimmed.isEmpty {
            SecretsStore.saveOllamaKey(trimmed)
        }
        rebuildProviders()
        startLoop()
        Task { await refresh() }
    }

    func clearOllamaKey() {
        ollamaSessionKey = nil
        SecretsStore.clearOllamaKey()
        rebuildProviders()
        startLoop()
        Task { await refresh() }
    }

    func openConfigFile() {
        let url = ConfigStore.ensureExists()
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    func quit() {
        NSApplication.shared.terminate(nil)
    }

    // MARK: - Loading

    private func load(initial: Bool) {
        do {
            let loaded = try ConfigStore.loadOrCreate()
            config = loaded
            configError = nil
            rebuildProviders()
        } catch {
            configError = ConfigError.wrapping(error).errorDescription
            if initial { rebuildProviders() }
        }
        startLoop()
    }

    private func rebuildProviders() {
        providers = ProviderRegistry.makeProviders(
            from: config,
            transport: transport,
            environment: .live,
            ollamaSessionKey: ollamaSessionKey
        )
    }

    private func startLoop() {
        loop?.cancel()
        let interval = TimeInterval(max(30, config.refreshIntervalSeconds))
        loop = Task { [weak self] in
            while !Task.isCancelled {
                await self?.refresh()
                try? await Task.sleep(nanoseconds: UInt64(interval * 1_000_000_000))
            }
        }
    }
}
