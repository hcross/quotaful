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

/// The circular quota gauge: grey disc, weekly sector on the outer ring, an
/// optional smaller 5-hour sector in the centre, and up to two thin rims flush
/// against the disc for the extra allowances.
struct QuotaPie: View {
    let fraction: Double?
    let innerFraction: Double?
    let colour: Color
    let innerColour: Color
    var rims: [Double] = []
    var size: CGFloat = 18

    private let rimWidth: CGFloat = 1.5
    private let rimSpacing: CGFloat = 2.5

    var body: some View {
        let rimCount = min(2, rims.count)
        let overall = rimCount == 0
            ? size
            : size + 2 * rimWidth + CGFloat(rimCount - 1) * rimSpacing

        ZStack {
            ZStack {
                Circle().fill(Color.gray.opacity(0.22))
                if let fraction {
                    Wedge(fraction: fraction)
                        .fill(colour)
                        .padding(0.5)
                }
                if let innerFraction {
                    Circle()
                        .fill(Color(nsColor: .windowBackgroundColor))
                        .frame(width: size * 0.62, height: size * 0.62)
                    Wedge(fraction: innerFraction)
                        .fill(innerColour)
                        .frame(width: size * 0.54, height: size * 0.54)
                }
            }
            .frame(width: size, height: size)

            ForEach(0..<rimCount, id: \.self) { index in
                let diameter = size + rimWidth + CGFloat(index) * rimSpacing
                Circle()
                    .trim(from: 0, to: min(1, max(0, rims[index])))
                    .stroke(
                        QuotaPalette.rim(index),
                        style: StrokeStyle(lineWidth: rimWidth, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .frame(width: diameter, height: diameter)
            }
        }
        .frame(width: overall, height: overall)
        .accessibilityHidden(true)
    }
}

enum QuotaPalette {
    /// Distinct colour for the extra windows shown as tooltips.
    static let other = Color.purple

    /// Distinct colours for the rims of the extra allowances.
    static func rim(_ index: Int) -> Color {
        index == 0 ? .purple : .teal
    }

    /// Severity is always read from the remaining fraction: red at 10% or
    /// less, orange at 25% or less, then green (remaining) or blue (used).
    static func color(remaining: Double?, basis: DisplayBasis) -> Color {
        guard let remaining else { return .secondary }
        if remaining <= 0.10 { return .red }
        if remaining <= 0.25 { return .orange }
        return basis == .remaining ? .green : .blue
    }
}
