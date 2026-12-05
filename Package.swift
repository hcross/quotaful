// swift-tools-version: 6.0
// SPDX-License-Identifier: Apache-2.0
import PackageDescription

let package = Package(
    name: "Quotaful",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "Quotaful", targets: ["Quotaful"]),
        .library(name: "QuotafulCore", targets: ["QuotafulCore"]),
    ],
    targets: [
        .target(
            name: "QuotafulCore",
            path: "Sources/QuotafulCore",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .executableTarget(
            name: "Quotaful",
            dependencies: ["QuotafulCore"],
            path: "Sources/Quotaful",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .executableTarget(
            name: "QuotafulChecks",
            dependencies: ["QuotafulCore"],
            path: "Sources/QuotafulChecks",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
    ]
)
