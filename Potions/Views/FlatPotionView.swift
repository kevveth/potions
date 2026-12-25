import SwiftUI

/// Draws one Potion as a flat, still outline of the popover's bottle, in either style. For
/// the menu bar, where the 3D one is too small to read, and for Macs without Metal.
struct FlatPotionView: View {
    /// The Level to show.
    var level: Level
    /// The liquid's colour.
    var liquid: Color
    /// The outline's and stopper's colour.
    var glass: Color
    /// The outline's width.
    var lineWidth: CGFloat
    /// How the bottle looks.
    var style = PotionStyle.standard
    /// Dims the liquid, because the Reading may no longer be right.
    var isStale = false

    /// How far up the frame a full Potion's liquid reaches (the rest is neck and stopper).
    private let fullHeight = 0.62

    var body: some View {
        switch style {
        case .smooth: drawing(bottle: RoundBottle(), stopper: Cork())
        case .lowPoly: drawing(bottle: FacetedShape.bottle, stopper: FacetedShape.stopper)
        }
    }

    private func drawing(bottle: some Shape, stopper: some Shape) -> some View {
        GeometryReader { proxy in
            ZStack(alignment: .bottom) {
                bottle.fill(glass.opacity(0.15))
                Rectangle()
                    .fill(liquid)
                    .frame(height: proxy.size.height * fullHeight * level.percent / 100)
                    .saturation(isStale ? 0.3 : 1)
                    .opacity(isStale ? 0.45 : 1)
            }
            .clipShape(bottle)
            .overlay {
                bottle.stroke(
                    glass, style: StrokeStyle(lineWidth: lineWidth, lineJoin: .round)
                )
            }
            .overlay { stopper.fill(glass) }
        }
    }
}

/// A straight-edged shape, given as points in its frame from (0, 0) at the top left to
/// (1, 1).
private struct FacetedShape: Shape {
    let points: [CGPoint]

    /// The right half, from top to bottom. The left half mirrors it.
    private init(rightHalf: [(x: CGFloat, y: CGFloat)]) {
        points = rightHalf.map { CGPoint(x: $0.x, y: $0.y) }
            + rightHalf.reversed().map { CGPoint(x: 1 - $0.x, y: $0.y) }
    }

    static let bottle = FacetedShape(
        rightHalf: [(0.68, 0.24), (0.68, 0.36), (0.95, 0.58), (1, 0.76), (0.76, 1)])
    static let stopper = FacetedShape(
        rightHalf: [(0.60, 0), (0.74, 0.09), (0.63, 0.2)])

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.addLines(points.map {
            CGPoint(x: rect.minX + $0.x * rect.width, y: rect.minY + $0.y * rect.height)
        })
        path.closeSubpath()
        return path
    }
}

/// A narrow neck over a wide, round-bottomed belly, in the same frame as `FacetedShape`.
private struct RoundBottle: Shape {
    func path(in rect: CGRect) -> Path {
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * rect.width, y: rect.minY + y * rect.height)
        }

        var path = Path()
        path.move(to: point(0.33, 0.2))
        path.addLine(to: point(0.33, 0.36))
        path.addCurve(to: point(0, 0.7), control1: point(0.33, 0.44), control2: point(0, 0.48))
        path.addCurve(to: point(0.32, 1), control1: point(0, 0.89), control2: point(0.12, 1))
        path.addLine(to: point(0.68, 1))
        path.addCurve(to: point(1, 0.7), control1: point(0.88, 1), control2: point(1, 0.89))
        path.addCurve(to: point(0.67, 0.36), control1: point(1, 0.48), control2: point(0.67, 0.44))
        path.addLine(to: point(0.67, 0.2))
        path.closeSubpath()
        return path
    }
}

/// The round bottle's cork.
private struct Cork: Shape {
    func path(in rect: CGRect) -> Path {
        let cork = CGRect(
            x: rect.minX + 0.28 * rect.width, y: rect.minY + 0.02 * rect.height,
            width: 0.44 * rect.width, height: 0.13 * rect.height
        )
        return Path(roundedRect: cork, cornerRadius: cork.height * 0.3)
    }
}

#Preview {
    HStack(spacing: 16) {
        ForEach(PotionStyle.allCases, id: \.self) { style in
            FlatPotionView(level: .full, liquid: .orange, glass: .secondary, lineWidth: 1.5, style: style)
            FlatPotionView(level: Level(percent: 12), liquid: .red, glass: .secondary, lineWidth: 1.5, style: style)
        }
    }
    .frame(width: 130, height: 20)
    .padding()
}
