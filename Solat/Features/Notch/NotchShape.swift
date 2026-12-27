import SwiftUI

/// The notch's outline: shoulders that curve out into the screen's edge, and round corners below, as the housing has.
/// The shoulders take `flare` points of the width on each side.
nonisolated struct NotchShape: Shape {
    var flare: CGFloat
    var cornerRadius: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(flare, cornerRadius) }
        set { (flare, cornerRadius) = (newValue.first, newValue.second) }
    }

    func path(in rect: CGRect) -> Path {
        let flare = max(0, min(flare, rect.width / 2, rect.height / 2))
        let left = rect.minX + flare
        let right = rect.maxX - flare
        let radius = max(0, min(cornerRadius, (right - left) / 2, rect.height - flare))
        // Less than a circle's 0.45, so the curve starts gently, like the system's continuous corners.
        let pull = radius * 0.35

        return Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.minY))
            path.addQuadCurve(to: CGPoint(x: left, y: rect.minY + flare), control: CGPoint(x: left, y: rect.minY))
            path.addLine(to: CGPoint(x: left, y: rect.maxY - radius))
            path.addCurve(to: CGPoint(x: left + radius, y: rect.maxY),
                          control1: CGPoint(x: left, y: rect.maxY - pull),
                          control2: CGPoint(x: left + pull, y: rect.maxY))
            path.addLine(to: CGPoint(x: right - radius, y: rect.maxY))
            path.addCurve(to: CGPoint(x: right, y: rect.maxY - radius),
                          control1: CGPoint(x: right - pull, y: rect.maxY),
                          control2: CGPoint(x: right, y: rect.maxY - pull))
            path.addLine(to: CGPoint(x: right, y: rect.minY + flare))
            path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY), control: CGPoint(x: right, y: rect.minY))
            path.closeSubpath()
        }
    }
}
