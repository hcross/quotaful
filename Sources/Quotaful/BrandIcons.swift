// SPDX-License-Identifier: Apache-2.0
import AppKit
import SwiftUI
import QuotafulCore

/// Brand marks bundled under `Contents/Resources/Icons/<brand>/`.
/// The colour variant is used in the popover, the monochrome one as a template
/// in the menu bar so macOS can tint it. Sources: `assets/icons/NOTICE.md`.
enum BrandIcon: String {
    case claudeCode = "claude-code"
    case antigravity
    case ollama

    static func forKind(_ kind: ProviderKind) -> BrandIcon? {
        switch kind {
        case .claudeTeams: return .claudeCode
        case .googleAI: return .antigravity
        case .ollamaCloud: return .ollama
        }
    }

    func image(template: Bool) -> NSImage? {
        let key = "\(rawValue)-\(template)"
        if let cached = BrandIconCache.images[key] { return cached }
        guard
            let url = Bundle.main.url(
                forResource: template ? "mono" : "color",
                withExtension: "svg",
                subdirectory: "Icons/\(rawValue)"
            ),
            let image = NSImage(contentsOf: url)
        else { return nil }
        image.isTemplate = template
        BrandIconCache.images[key] = image
        return image
    }
}

private enum BrandIconCache {
    static var images: [String: NSImage] = [:]
}

/// Renders the brand mark when it is bundled and falls back to the SF Symbol.
struct ProviderMark: View {
    let kind: ProviderKind?
    let symbol: String
    var size: CGFloat = 16
    var template: Bool = false

    var body: some View {
        if let kind,
           let icon = BrandIcon.forKind(kind),
           let image = icon.image(template: template) {
            Image(nsImage: image)
                .resizable()
                .interpolation(.high)
                .aspectRatio(contentMode: .fit)
                .frame(width: size, height: size)
        } else {
            Image(systemName: symbol)
                .frame(width: size, height: size)
        }
    }
}
