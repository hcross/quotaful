// SPDX-License-Identifier: Apache-2.0
import AppKit
import Combine
import SwiftUI
import QuotafulCore

/// Owns the status item, the popover and the settings window.
///
/// `MenuBarExtra` drops composed labels, so the status item is an AppKit one
/// whose image is rendered from SwiftUI. That keeps icons, pies and values.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let store = AppStore()

    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private var settingsWindow: NSWindow?
    private var cancellables: Set<AnyCancellable> = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.target = self
        statusItem.button?.action = #selector(togglePopover)
        statusItem.button?.imagePosition = .imageOnly

        popover = NSPopover()
        popover.behavior = .transient
        popover.contentViewController = NSHostingController(
            rootView: QuotaPopoverView(
                store: store,
                onOpenSettings: { [weak self] in self?.showSettings() }
            )
        )

        store.objectWillChange
            .sink { [weak self] _ in
                DispatchQueue.main.async { self?.renderLabel() }
            }
            .store(in: &cancellables)

        DistributedNotificationCenter.default.addObserver(
            forName: Notification.Name("AppleInterfaceThemeChangedNotification"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.renderLabel() }
        }

        renderLabel()
    }

    // MARK: - Status item

    private func renderLabel() {
        let renderer = ImageRenderer(content: MenuBarContent(store: store, dark: isDark))
        renderer.scale = 2
        guard let image = renderer.nsImage else { return }
        image.isTemplate = false
        statusItem.button?.image = image
    }

    private var isDark: Bool {
        let appearance = statusItem.button?.effectiveAppearance
            ?? NSApp.effectiveAppearance
        return appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
    }

    @objc private func togglePopover() {
        guard let button = statusItem.button else { return }
        if popover.isShown {
            popover.performClose(nil)
        } else {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    // MARK: - Settings

    func showSettings() {
        if settingsWindow == nil {
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 640, height: 680),
                styleMask: [.titled, .closable],
                backing: .buffered,
                defer: false
            )
            window.title = "Quotaful Settings"
            window.contentViewController = NSHostingController(
                rootView: SettingsView(store: store)
            )
            window.center()
            window.isReleasedWhenClosed = false
            settingsWindow = window
        }
        popover.performClose(nil)
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }
}
