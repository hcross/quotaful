// SPDX-License-Identifier: Apache-2.0
import Foundation

public struct CLIResult: Sendable, Equatable {
    public let status: Int32
    public let stdout: String
    public let stderr: String

    public init(status: Int32, stdout: String, stderr: String) {
        self.status = status
        self.stdout = stdout
        self.stderr = stderr
    }

    public var succeeded: Bool { status == 0 }
}

public protocol CLIRunning: Sendable {
    func run(binary: String, arguments: [String]) async -> CLIResult?
}

private final class TimeoutFlag: @unchecked Sendable {
    var timedOut = false
}

/// Runs a local CLI with a fixed binary name and fixed arguments, resolved
/// through the user's login shell so asdf shims and Homebrew are visible.
public struct LocalCLI: CLIRunning {
    public init() {}

    public static func resolve(_ binary: String, timeout: TimeInterval = 10) -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/zsh")
        process.arguments = ["-lc", "command -v \(binary)"]
        let output = Pipe()
        process.standardOutput = output
        process.standardError = Pipe()
        let finished = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in finished.signal() }
        do {
            try process.run()
        } catch {
            return nil
        }
        if finished.wait(timeout: .now() + timeout) == .timedOut {
            process.terminate()
            return nil
        }
        guard process.terminationStatus == 0 else { return nil }
        let path = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return path.isEmpty ? nil : path
    }

    public func run(binary: String, arguments: [String]) async -> CLIResult? {
        guard let path = Self.resolve(binary) else { return nil }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        let output = Pipe()
        let errors = Pipe()
        process.standardOutput = output
        process.standardError = errors

        let flag = TimeoutFlag()
        let status: Int32 = await withCheckedContinuation { continuation in
            process.terminationHandler = { finished in
                continuation.resume(returning: finished.terminationStatus)
            }
            do {
                try process.run()
            } catch {
                continuation.resume(returning: -1)
                return
            }
            DispatchQueue.global().asyncAfter(deadline: .now() + 20) {
                if process.isRunning {
                    flag.timedOut = true
                    process.terminate()
                }
            }
        }
        if flag.timedOut || status < 0 { return nil }
        let stdout = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        let stderr = String(decoding: errors.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        return CLIResult(status: status, stdout: stdout, stderr: stderr)
    }
}
