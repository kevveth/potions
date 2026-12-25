import SwiftUI

/// Draws one Potion as a flat, still outline of the popover's low-poly bottle. For the
/// menu bar, where the 3D one is too small to read, and for Macs without Metal.
struct FlatPotionView: View {
    /// The Level to show.
    var level: Level
    /// The liquid's colour.
    var liquid: Color
    /// The outline's and stopper's colour.
    var glass: Color
    /// The outline's width.
    var lineWidth: CGFloat
    /// Dims the liquid, because the Reading may no longer be right.
    var isStale = false

    /// How far up the frame a full Potion's liquid reaches (the rest is neck and stopper).
    private let fullHeight = 0.62

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .bottom) {
                FacetedShape.bottle.fill(glass.opacity(0.15))
                Rectangle()
                    .fill(liquid)
                    .frame(height: proxy.size.height * fullHeight * level.percent / 100)
                    .saturation(isStale ? 0.3 : 1)
                    .opacity(isStale ? 0.45 : 1)
            }
            .clipShape(FacetedShape.bottle)
            .overlay {
                FacetedShape.bottle.stroke(
                    glass, style: StrokeStyle(lineWidth: lineWidth, lineJoin: .round)
                )
            }
            .overlay { FacetedShape.stopper.fill(glass) }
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

#Preview {
    HStack(spacing: 16) {
        FlatPotionView(level: .full, liquid: .orange, glass: .secondary, lineWidth: 1.5)
        FlatPotionView(level: Level(percent: 12), liquid: .red, glass: .secondary, lineWidth: 1.5)
        FlatPotionView(level: .empty, liquid: .clear, glass: .secondary, lineWidth: 1.5)
    }
    .frame(width: 100, height: 20)
    .padding()
}
