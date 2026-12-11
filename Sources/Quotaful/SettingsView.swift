// SPDX-License-Identifier: Apache-2.0
import SwiftUI
import AppKit
import QuotafulCore

private enum IconTargetKind: Hashable {
    case provider
    case window
}

@MainActor
final class SettingsModel: ObservableObject {
    @Published var draft: AppConfig = .default
    @Published var errorMessage: String?
    @Published var statuses: [ProviderKind: AuthenticationSource] = [:]
    @Published var ollamaKey: String = ""
    @Published var rememberKey: Bool = false
    let store: AppStore
    private var loaded = false

    init(store: AppStore) {
        self.store = store
    }

    func loadIfNeeded() {
        guard !loaded else { return }
        draft = store.config
        loaded = true
        refreshStatuses()
    }

    func refreshStatuses() {
        var next: [ProviderKind: AuthenticationSource] = [:]
        for provider in draft.providers {
            next[provider.kind] = store.authenticationSource(for: provider.kind)
        }
        statuses = next
    }

    func connect(_ kind: ProviderKind) {
        if store.startCLILogin(for: kind) {
            Task {
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                refreshStatuses()
            }
        } else {
            errorMessage = L10n.format(
                "auth.cliMissing",
                store.language,
                ProviderCLI.loginCommand(for: kind) ?? kind.defaultDisplayName
            )
        }
    }

    func applyOllamaKey() {
        store.applyOllamaKey(ollamaKey, remember: rememberKey)
        ollamaKey = ""
        refreshStatuses()
    }

    func clearOllamaKey() {
        store.clearOllamaKey()
        refreshStatuses()
    }

    func unlockOllamaKey() {
        store.unlockOllamaKey()
        refreshStatuses()
    }

    /// Returns true when the configuration was written.
    func save() -> Bool {
        if let error = store.saveConfig(draft) {
            errorMessage = error
            return false
        }
        errorMessage = nil
        return true
    }
}

struct SettingsView: View {
    @StateObject private var model: SettingsModel

    init(store: AppStore) {
        _model = StateObject(wrappedValue: SettingsModel(store: store))
    }

    private var store: AppStore { model.store }
    private var language: Language { model.store.language }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L10n.t("settings.title", language))
                .font(.title3.bold())

            Form {
                Section(L10n.t("settings.display", language)) {
                    Picker(L10n.t("settings.mode", language), selection: $model.draft.displayMode) {
                        Text("focus").tag(DisplayMode.focus)
                        Text("text").tag(DisplayMode.text)
                        Text("multi").tag(DisplayMode.multi)
                    }
                    .pickerStyle(.segmented)

                    Picker(L10n.t("settings.show", language), selection: $model.draft.displayBasis) {
                        Text(L10n.t("settings.remaining", language))
                            .tag(DisplayBasis.remaining)
                        Text(L10n.t("settings.used", language))
                            .tag(DisplayBasis.used)
                    }
                    .pickerStyle(.segmented)

                    Toggle(
                        L10n.t("settings.innerGauge", language),
                        isOn: $model.draft.innerGauge
                    )

                    HStack {
                        Text(L10n.t("settings.interval", language))
                        Spacer()
                        Stepper(
                            value: $model.draft.refreshIntervalSeconds,
                            in: 30...3600,
                            step: 30
                        ) {
                            Text("\(model.draft.refreshIntervalSeconds) s")
                                .monospacedDigit()
                        }
                    }
                }

                Section(L10n.t("settings.providers", language)) {
                    ForEach(model.draft.providers.indices, id: \.self) { index in
                        providerEditor(index)
                    }
                }

                Section(L10n.t("settings.icons", language)) {
                    iconEditor
                    Text(L10n.t("settings.manualHint", language))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .formStyle(.grouped)

            if let errorMessage = model.errorMessage {
                Text(errorMessage)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack {
                Button(L10n.t("settings.reveal", language)) {
                    store.openConfigFile()
                }
                .buttonStyle(.link)
                Spacer()
                Button(L10n.t("settings.cancel", language)) { close() }
                Button(L10n.t("settings.save", language)) {
                    if model.save() { close() }
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(16)
        .frame(width: 620, height: 600)
        .onAppear { model.loadIfNeeded() }
    }

    // MARK: - Providers

    @ViewBuilder
    private func providerEditor(_ index: Int) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Toggle(isOn: $model.draft.providers[index].enabled) {
                Text(model.draft.providers[index].resolvedDisplayName)
                    .font(.subheadline.weight(.semibold))
            }

            HStack(spacing: 8) {
                TextField(
                    L10n.t("settings.name", language),
                    text: displayNameBinding(index)
                )
                Picker("", selection: $model.draft.providers[index].acquisition.type) {
                    ForEach(AcquisitionType.allCases, id: \.self) { type in
                        Text(type.rawValue).tag(type)
                    }
                }
                .labelsHidden()
                .frame(width: 140)
            }

            HStack(spacing: 8) {
                Text(L10n.t("settings.threshold", language))
                TextField("", text: thresholdBinding(index))
                    .frame(width: 60)
                Text("%").foregroundStyle(.secondary)
                Spacer()
            }

            authenticationRow(kind: model.draft.providers[index].kind)
        }
        .padding(.vertical, 2)
    }

    @ViewBuilder
    private func authenticationRow(kind: ProviderKind) -> some View {
        let source = model.statuses[kind] ?? .missing
        HStack(spacing: 6) {
            Circle()
                .fill(source == .missing ? Color.orange : Color.green)
                .frame(width: 6, height: 6)
            Text(statusText(source))
                .font(.caption2)
                .foregroundStyle(.secondary)
            Spacer()
            if kind == .ollamaCloud {
                Button(L10n.t("auth.createKey", language)) {
                    store.openOllamaKeys()
                }
                .controlSize(.small)
            } else {
                Button(L10n.t("auth.connect", language)) {
                    model.connect(kind)
                }
                .controlSize(.small)
            }
        }

        if kind == .ollamaCloud {
            HStack(spacing: 6) {
                SecureField(L10n.t("auth.ollamaKey", language), text: $model.ollamaKey)
                Toggle(L10n.t("auth.remember", language), isOn: $model.rememberKey)
                    .toggleStyle(.checkbox)
                Button(L10n.t("auth.apply", language)) {
                    model.applyOllamaKey()
                }
                .disabled(model.ollamaKey.trimmingCharacters(in: .whitespaces).isEmpty)
                Button(L10n.t("auth.unlock", language)) {
                    model.unlockOllamaKey()
                }
                .disabled(!OllamaKeychain.exists())
                Button(L10n.t("auth.clear", language)) {
                    model.clearOllamaKey()
                }
            }
            .controlSize(.small)
        }
    }

    private func statusText(_ source: AuthenticationSource) -> String {
        guard source != .missing else {
            return L10n.t("auth.missing", language)
        }
        return L10n.format(
            "auth.detected",
            language,
            L10n.t("auth.src.\(source.rawValue)", language)
        )
    }

    private func displayNameBinding(_ index: Int) -> Binding<String> {
        Binding(
            get: { model.draft.providers[index].displayName ?? "" },
            set: { newValue in
                model.draft.providers[index].displayName = newValue.isEmpty ? nil : newValue
            }
        )
    }

    private func thresholdBinding(_ index: Int) -> Binding<String> {
        Binding(
            get: {
                guard let value = model.draft.providers[index].alertThreshold else { return "" }
                return String(Int((value * 100).rounded()))
            },
            set: { newValue in
                let trimmed = newValue.trimmingCharacters(in: .whitespaces)
                if trimmed.isEmpty {
                    model.draft.providers[index].alertThreshold = nil
                } else if let percent = Double(trimmed) {
                    model.draft.providers[index].alertThreshold = min(1, max(0, percent / 100))
                }
            }
        )
    }

    // MARK: - Icon slots

    private var iconEditor: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(Array(model.draft.icons.enumerated()), id: \.offset) { index, slot in
                HStack(spacing: 6) {
                    Picker("", selection: providerBinding(index)) {
                        ForEach(model.draft.providers) { provider in
                            Text(provider.resolvedDisplayName).tag(provider.id)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 170)

                    Picker("", selection: kindBinding(index)) {
                        Text(L10n.t("settings.provider", language))
                            .tag(IconTargetKind.provider)
                        Text(L10n.t("settings.window", language))
                            .tag(IconTargetKind.window)
                    }
                    .labelsHidden()
                    .frame(width: 130)

                    if case .window = slot {
                        TextField(
                            L10n.t("settings.windowId", language),
                            text: windowBinding(index)
                        )
                        .frame(width: 110)
                    }

                    Spacer()

                    Button { move(index, by: -1) } label: {
                        Image(systemName: "arrow.up")
                    }
                    .disabled(index == 0)

                    Button { move(index, by: 1) } label: {
                        Image(systemName: "arrow.down")
                    }
                    .disabled(index >= model.draft.icons.count - 1)

                    Button { removeSlot(index) } label: {
                        Image(systemName: "minus.circle")
                    }
                }
                .buttonStyle(.borderless)
            }

            Button(L10n.t("settings.addSlot", language)) { addSlot() }
                .disabled(model.draft.providers.isEmpty)
        }
    }

    private func providerBinding(_ index: Int) -> Binding<String> {
        Binding(
            get: { model.draft.icons[index].providerID },
            set: { newID in
                switch model.draft.icons[index] {
                case .provider:
                    model.draft.icons[index] = .provider(provider: newID)
                case .window(_, let windowID):
                    model.draft.icons[index] = .window(provider: newID, window: windowID)
                }
            }
        )
    }

    private func kindBinding(_ index: Int) -> Binding<IconTargetKind> {
        Binding(
            get: {
                if case .provider = model.draft.icons[index] { return .provider }
                return .window
            },
            set: { kind in
                let providerID = model.draft.icons[index].providerID
                switch kind {
                case .provider:
                    model.draft.icons[index] = .provider(provider: providerID)
                case .window:
                    if case .window = model.draft.icons[index] { return }
                    let windowID = store.states
                        .first { $0.providerID == providerID }?
                        .windows.first?.id ?? "5h"
                    model.draft.icons[index] = .window(provider: providerID, window: windowID)
                }
            }
        )
    }

    private func windowBinding(_ index: Int) -> Binding<String> {
        Binding(
            get: {
                if case .window(_, let windowID) = model.draft.icons[index] { return windowID }
                return ""
            },
            set: { newValue in
                model.draft.icons[index] = .window(
                    provider: model.draft.icons[index].providerID,
                    window: newValue
                )
            }
        )
    }

    private func move(_ index: Int, by offset: Int) {
        let target = index + offset
        guard model.draft.icons.indices.contains(index),
              model.draft.icons.indices.contains(target)
        else { return }
        model.draft.icons.swapAt(index, target)
    }

    private func removeSlot(_ index: Int) {
        guard model.draft.icons.indices.contains(index) else { return }
        model.draft.icons.remove(at: index)
    }

    private func addSlot() {
        guard let provider = model.draft.providers.first(where: \.enabled)
            ?? model.draft.providers.first
        else { return }
        model.draft.icons.append(.provider(provider: provider.id))
    }

    // MARK: - Actions

    private func close() {
        NSApp.keyWindow?.performClose(nil)
    }
}
