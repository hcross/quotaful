// SPDX-License-Identifier: Apache-2.0
import Foundation

public enum Language: String, Sendable, CaseIterable {
    case en
    case fr

    public static func system(preferred: [String] = Locale.preferredLanguages) -> Language {
        guard let first = preferred.first?.lowercased() else { return .en }
        return first.hasPrefix("fr") ? .fr : .en
    }
}

/// In-module localisation table. String Catalogs need Xcode, which the project
/// deliberately does not require; this table gives the same French and English
/// coverage with no build-time tool.
public enum L10n {
    static let tables: [Language: [String: String]] = [
        .en: [
            "tagline": "Never run empty.",
            "refresh": "Refresh",
            "config": "Config",
            "reload": "Reload",
            "quit": "Quit",
            "updated": "Updated %@",
            "neverUpdated": "Never updated",
            "noProviders": "No provider enabled. Open the configuration to add one.",
            "stale": "Last good values from %@",
            "remaining": "%@ remaining",
            "resetPending": "Reset pending",
            "windowReset": "resets at %@",
            "refreshing": "Refreshing…",
            "accessibility.focus": "Quotaful, %@ remaining",
            "accessibility.noData": "Quotaful, no data",
            "accessibility.chip": "%@, %@ remaining",
            "accessibility.unknown": "%@, unknown",
        ],
        .fr: [
            "tagline": "Never run empty.",
            "refresh": "Rafraîchir",
            "config": "Configuration",
            "reload": "Recharger",
            "quit": "Quitter",
            "updated": "Mis à jour à %@",
            "neverUpdated": "Jamais mis à jour",
            "noProviders": "Aucun fournisseur activé. Ouvrez la configuration pour en ajouter un.",
            "stale": "Dernières bonnes valeurs de %@",
            "remaining": "%@ restants",
            "resetPending": "Remise à zéro en attente",
            "windowReset": "remise à zéro à %@",
            "refreshing": "Rafraîchissement…",
            "accessibility.focus": "Quotaful, %@ restants",
            "accessibility.noData": "Quotaful, aucune donnée",
            "accessibility.chip": "%@, %@ restants",
            "accessibility.unknown": "%@, inconnu",
        ],
    ]

    public static func t(_ key: String, _ language: Language) -> String {
        tables[language]?[key] ?? tables[.en]?[key] ?? key
    }

    public static func format(_ key: String, _ language: Language, _ arguments: CVarArg...) -> String {
        String(format: t(key, language), arguments: arguments)
    }

    /// Compact percentage for the menu bar: no locale spacing, four characters at most.
    public static func compactPercent(_ fraction: Double) -> String {
        "\(Int((fraction * 100).rounded()))%"
    }
}
