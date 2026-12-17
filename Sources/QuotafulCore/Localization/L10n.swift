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
            "settings.title": "Settings",
            "settings.display": "Display",
            "settings.mode": "Menu bar mode",
            "settings.interval": "Refresh interval",
            "settings.providers": "Providers",
            "settings.name": "Display name",
            "settings.acquisition": "Acquisition",
            "settings.threshold": "Alert threshold",
            "settings.icons": "Icon slots",
            "settings.provider": "Provider",
            "settings.window": "Window",
            "settings.windowId": "Window id",
            "settings.addSlot": "Add slot",
            "settings.cancel": "Cancel",
            "settings.save": "Save",
            "settings.reveal": "Reveal configuration file",
            "settings.manualHint": "Manual windows and per-window thresholds are edited in the configuration file.",
            "used": "%@ used",
            "accessibility.focusUsed": "Quotaful, %@ used",
            "accessibility.chipUsed": "%@, %@ used",
            "settings.show": "Show",
            "settings.remaining": "Remaining",
            "settings.used": "Used",
            "settings.innerGauge": "Show the 5-hour quota as an inner ring",
            "settings.showPercentage": "Show the weekly percentage",
            "group.weekly": "Weekly",
            "group.fiveHour": "5 h",
            "group.main": "Weekly / 5 h",
            "group.others": "Other limits",
            "auth.detected": "Detected: %@",
            "auth.missing": "No credential detected",
            "auth.connect": "Sign in via CLI",
            "auth.createKey": "Create an API key",
            "auth.cliMissing": "Command not found: %@",
            "auth.ollamaKey": "API key",
            "auth.remember": "Remember in Keychain",
            "auth.apply": "Use key",
            "auth.clear": "Forget key",
            "auth.unlock": "Unlock",
            "auth.src.claudeFile": "Claude credentials file",
            "auth.src.claudeKeychain": "Claude Keychain",
            "auth.src.geminiFile": "Gemini CLI credentials",
            "auth.src.antigravityCLI": "Antigravity CLI",
            "auth.src.ollamaSessionKey": "session API key",
            "auth.src.ollamaStoredKey": "stored API key",
            "auth.src.ollamaEnvironment": "OLLAMA_API_KEY",
                        "auth.src.missing": "",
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
            "settings.title": "Réglages",
            "settings.display": "Affichage",
            "settings.mode": "Mode de la barre des tâches",
            "settings.interval": "Intervalle de rafraîchissement",
            "settings.providers": "Fournisseurs",
            "settings.name": "Nom affiché",
            "settings.acquisition": "Acquisition",
            "settings.threshold": "Seuil d'alerte",
            "settings.icons": "Emplacements d'icônes",
            "settings.provider": "Fournisseur",
            "settings.window": "Fenêtre",
            "settings.windowId": "Identifiant de fenêtre",
            "settings.addSlot": "Ajouter un emplacement",
            "settings.cancel": "Annuler",
            "settings.save": "Enregistrer",
            "settings.reveal": "Révéler le fichier de configuration",
            "settings.manualHint": "Les fenêtres manuelles et les seuils par fenêtre s'éditent dans le fichier de configuration.",
            "used": "%@ utilisés",
            "accessibility.focusUsed": "Quotaful, %@ utilisés",
            "accessibility.chipUsed": "%@, %@ utilisés",
            "settings.show": "Afficher",
            "settings.remaining": "Restant",
            "settings.used": "Utilisé",
            "settings.innerGauge": "Afficher le forfait 5 h en anneau intérieur",
            "settings.showPercentage": "Afficher le pourcentage hebdomadaire",
            "group.weekly": "Hebdo",
            "group.fiveHour": "5 h",
            "group.main": "Hebdo / 5 h",
            "group.others": "Autres limites",
            "auth.detected": "Détecté : %@",
            "auth.missing": "Aucun identifiant détecté",
            "auth.connect": "Se connecter via le CLI",
            "auth.createKey": "Créer une clé API",
            "auth.cliMissing": "Commande introuvable : %@",
            "auth.ollamaKey": "Clé API",
            "auth.remember": "Mémoriser dans le trousseau",
            "auth.apply": "Utiliser la clé",
            "auth.clear": "Oublier la clé",
            "auth.unlock": "Déverrouiller",
            "auth.src.claudeFile": "fichier d'identifiants Claude",
            "auth.src.claudeKeychain": "trousseau Claude",
            "auth.src.geminiFile": "identifiants du CLI Gemini",
            "auth.src.antigravityCLI": "CLI Antigravity",
            "auth.src.ollamaSessionKey": "clé API de session",
            "auth.src.ollamaStoredKey": "clé API mémorisée",
            "auth.src.ollamaEnvironment": "OLLAMA_API_KEY",
                        "auth.src.missing": "",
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
