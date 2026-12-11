// SPDX-License-Identifier: Apache-2.0
import SwiftUI
import QuotafulCore

/// A filled sector of `fraction` turns, starting at twelve o'clock.
struct Wedge: Shape {
    let fraction: Double

    func path(in rect: CGRect) -> Path {
        let clamped = min(1, max(0, fraction))
        var path = Path()
        guard clamped > 0 else { return path }
        if clamped >= 0.999 {
            path.addEllipse(in: rect)
            return path
        }
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = min(rect.width, rect.height) / 2
        path.move(to: center)
        path.addArc(
            center: center,
            radius: radius,
            startAngle: .degrees(-90),
            endAngle: .degrees(-90 + 360 * clamped),
            clockwise: false
        )
        path.closeSubpath()
        return path
    }
}

/// The circular quota gauge: a grey disc, a sector for the selected basis, and
/// an optional smaller sector for the 5-hour window.
struct QuotaPie: View {
    let fraction: Double?
    let innerFraction: Double?
    let colour: Color
    let innerColour: Color
    var size: CGFloat = 18

    var body: some View {
        ZStack {
            Circle().fill(Color.gray.opacity(0.22))

            if let fraction {
                Wedge(fraction: fraction)
                    .fill(colour)
                    .padding(1)
            }

            if let innerFraction {
                Circle()
                    .fill(Color(nsColor: .windowBackgroundColor))
                    .frame(width: size * 0.66, height: size * 0.66)
                Wedge(fraction: innerFraction)
                    .fill(innerColour)
                    .frame(width: size * 0.58, height: size * 0.58)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

enum QuotaPalette {
    /// Distinct colour for the extra windows shown as tooltips.
    static let other = Color.purple

    /// Severity is always read from the remaining fraction: red at 10% or
    /// less, orange at 25% or less, then green (remaining) or blue (used).
    static func color(remaining: Double?, basis: DisplayBasis) -> Color {
        guard let remaining else { return .secondary }
        if remaining <= 0.10 { return .red }
        if remaining <= 0.25 { return .orange }
        return basis == .remaining ? .green : .blue
    }
}
