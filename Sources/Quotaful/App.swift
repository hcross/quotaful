// SPDX-License-Identifier: Apache-2.0
import Foundation
import AppKit
import SwiftUI
import QuotafulCore

@main
@MainActor
struct QuotafulApp: App {
    @StateObject private var store = AppStore()

    init() {
        NSApplication.shared.setActivationPolicy(.accessory)
    }

    var body: some Scene {
        MenuBarExtra {
            QuotaPopoverView(store: store)
        } label: {
            StatusLabelView(store: store)
                .id(store.config.displayMode)
        }
        .menuBarExtraStyle(.window)

        Window("Quotaful Settings", id: "settings") {
            SettingsView(store: store)
        }
        .windowResizability(.contentSize)
        .defaultPosition(.center)
    }
}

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

    /// Remaining counterpart of the focus value, used for colour severity.
    var focusRemainingFraction: Double? {
        guard let focus = focusFraction else { return nil }
        return config.displayBasis == .remaining ? focus : 1 - focus
    }

    var hasAnyProvider: Bool {
        !states.isEmpty
    }

    var staleStates: [ProviderState] {
        states.filter(\.isStale)
    }

    var chips: [StatusChip] {
        config.icons.enumerated().map { index, slot in
            let state = states.first { $0.providerID == slot.providerID }
            let symbol = state?.symbol ?? "questionmark"
            let name = state?.displayName ?? slot.providerID
            switch slot {
            case .provider:
                return StatusChip(
                    id: index,
                    symbol: symbol,
                    name: name,
                    fraction: state?.meanFraction(basis: config.displayBasis),
                    kind: state?.kind,
                    failure: state?.failure
                )
            case .window(_, let windowID):
                let window = state?.windows.first { $0.id == windowID }
                return StatusChip(
                    id: index,
                    symbol: symbol,
                    name: "\(name) — \(window?.label ?? windowID)",
                    fraction: window?.knownFraction()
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

    /// Validates and writes a configuration. Returns an error message and
    /// writes nothing when the configuration is incoherent.
    func saveConfig(_ config: AppConfig) -> String? {
        do {
            try config.validate()
            try ConfigStore.save(config)
            self.config = config
            self.configError = nil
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
            sessionKey: ollamaSessionKey
        )
    }

    func startCLILogin(for kind: ProviderKind) -> Bool {
        guard CLILogin.isInstalled(kind) else { return false }
        CLILogin.launch(kind)
        return true
    }

    func unlockOllamaKey() {
        OllamaKeychain.reset()
        rebuildProviders()
        startLoop()
        Task { await refresh() }
    }

    func openOllamaKeys() {
        CLILogin.openOllamaKeys()
    }

    func applyOllamaKey(_ key: String, remember: Bool) {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        ollamaSessionKey = trimmed.isEmpty ? nil : trimmed
        if remember && !trimmed.isEmpty {
            _ = OllamaKeychain.save(trimmed)
        }
        rebuildProviders()
        startLoop()
        Task { await refresh() }
    }

    func clearOllamaKey() {
        ollamaSessionKey = nil
        OllamaKeychain.delete()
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
            let described = ConfigError.wrapping(error)
            configError = described.errorDescription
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
