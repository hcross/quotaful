// SPDX-License-Identifier: Apache-2.0
import AppKit
import Foundation
import QuotafulCore

/// Launches a provider's official login command in Terminal.
///
/// The command and binary come from fixed enum values, never from user input.
/// Terminal runs the user's login shell, so the CLI resolves the same way it
/// does interactively (asdf shims, Homebrew, local bins).
enum CLILogin {
    static func isInstalled(_ kind: ProviderKind) -> Bool {
        guard let binary = ProviderCLI.binary(for: kind) else { return false }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/zsh")
        process.arguments = ["-lc", "command -v \(binary)"]
        let output = Pipe()
        process.standardOutput = output
        process.standardError = Pipe()
        do {
            try process.run()
        } catch {
            return false
        }
        process.waitUntilExit()
        let data = output.fileHandleForReading.readDataToEndOfFile()
        return process.terminationStatus == 0 && !data.isEmpty
    }

    static func launch(_ kind: ProviderKind) {
        guard let command = ProviderCLI.loginCommand(for: kind) else { return }
        let script = """
        tell application "Terminal" to activate
        tell application "Terminal" to do script "\(command)"
        """
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-e", script]
        try? process.run()
    }

    static func openOllamaKeys() {
        if let url = ProviderCLI.ollamaAPIKeys {
            NSWorkspace.shared.open(url)
        }
    }
}
