import SwiftUI

/// Draws one Potion: a bottle with liquid up to its Level. All Potion drawing stays
/// behind this view, so it can be animated or replaced without touching the rest.
struct PotionView: View {
    var level: Level
    var liquid: Color
    var glass: Color = .secondary
    var lineWidth: CGFloat = 2
    /// Fills the bottle behind the liquid, to hide whatever is underneath.
    var backing: Color = .clear

    /// How far up the bottle a full Potion's liquid reaches (the rest is neck).
    private let fullHeight = 0.78

    var body: some View {
        GeometryReader { proxy in
            let corkHeight = proxy.size.height * 0.1
            let bottleHeight = proxy.size.height - corkHeight

            VStack(spacing: 0) {
                RoundedRectangle(cornerRadius: corkHeight * 0.3)
                    .fill(glass)
                    .frame(width: proxy.size.width * 0.44, height: corkHeight)

                ZStack(alignment: .bottom) {
                    BottleShape().fill(backing)
                    BottleShape().fill(glass.opacity(0.15))
                    Rectangle()
                        .fill(liquid)
                        .frame(height: bottleHeight * fullHeight * level.percent / 100)
                }
                .frame(height: bottleHeight)
                .clipShape(BottleShape())
                .overlay {
                    BottleShape().stroke(
                        glass, style: StrokeStyle(lineWidth: lineWidth, lineJoin: .round)
                    )
                }
            }
        }
    }
}

/// A narrow neck over a wide, round-bottomed body.
private struct BottleShape: Shape {
    func path(in rect: CGRect) -> Path {
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * rect.width, y: rect.minY + y * rect.height)
        }

        var path = Path()
        path.move(to: point(0.33, 0))
        path.addLine(to: point(0.33, 0.28))
        path.addCurve(to: point(0, 0.68), control1: point(0.33, 0.42), control2: point(0, 0.44))
        path.addCurve(to: point(0.32, 1), control1: point(0, 0.88), control2: point(0.12, 1))
        path.addLine(to: point(0.68, 1))
        path.addCurve(to: point(1, 0.68), control1: point(0.88, 1), control2: point(1, 0.88))
        path.addCurve(to: point(0.67, 0.28), control1: point(1, 0.44), control2: point(0.67, 0.42))
        path.addLine(to: point(0.67, 0))
        path.closeSubpath()
        return path
    }
}

#Preview {
    HStack {
        ForEach([100.0, 60, 15, 0], id: \.self) { percent in
            let level = Level(percent: percent)
            PotionView(level: level, liquid: Tool.claude.liquidColor(isLow: level.isLow))
                .frame(width: 60, height: 80)
        }
    }
    .padding()
}
