import SwiftUI

/// Draws one Potion flat and still, as the simplest shape that still reads as the style's
/// bottle: solid colour with no outline, paler above the liquid. For the menu bar, where
/// the 3D one is too small to read, and for Macs without Metal.
struct FlatPotionView: View {
    /// The Level to show.
    var level: Level
    /// The Potion's colour.
    var color: Color
    /// The bottle's colour when it's empty.
    var emptyColor: Color
    /// How the bottle looks.
    var style = PotionStyle.standard
    /// Fades the Potion, because the Reading may no longer be right.
    var isStale = false

    /// The share of the frame's height that a full Potion's liquid covers.
    private let fullHeight = 0.69
    /// The least that shows while anything is left, so a Low Potion doesn't look empty.
    private let leastHeight = 0.125

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .bottom) {
                bottle.fill(glass.opacity(0.32))
                stopper.fill(glass.opacity(level.readsZero ? 0.6 : 1))
                Rectangle()
                    .fill(color)
                    .frame(height: proxy.size.height * liquidHeight)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .clipShape(bottle)
            }
        }
        .aspectRatio(FlatShape.size.width / FlatShape.size.height, contentMode: .fit)
        .saturation(isStale ? 0.3 : 1)
        .opacity(isStale ? 0.45 : 1)
    }

    private var glass: Color { level.readsZero ? emptyColor : color }

    private var liquidHeight: Double {
        // The bottle ends a little above the bottom of the frame.
        level.readsZero ? 0 : 0.01 + max(leastHeight, fullHeight * level.percent / 100)
    }

    private var bottle: FlatShape { style == .smooth ? .round : .faceted }
    private var stopper: FlatShape { .stopper }
}

/// A part of the flat bottle, drawn in a frame `size` points large and scaled to fit.
private enum FlatShape: Shape {
    case round, faceted, stopper

    static let size = CGSize(width: 20, height: 20)

    func path(in rect: CGRect) -> Path {
        drawn.applying(
            CGAffineTransform(translationX: rect.minX, y: rect.minY)
                .scaledBy(x: rect.width / Self.size.width, y: rect.height / Self.size.height)
        )
    }

    private var drawn: Path {
        switch self {
        case .round:
            // Wide and full, on a flat base, so it doesn't look like a balloon.
            var path = Path()
            path.move(to: CGPoint(x: 6.8, y: 3))
            path.addLine(to: CGPoint(x: 6.8, y: 5))
            path.addCurve(
                to: CGPoint(x: 0.3, y: 12.4),
                control1: CGPoint(x: 3.2, y: 5.9), control2: CGPoint(x: 0.3, y: 8.5))
            path.addCurve(
                to: CGPoint(x: 7.6, y: 19.8),
                control1: CGPoint(x: 0.3, y: 17), control2: CGPoint(x: 3.7, y: 19.8))
            path.addLine(to: CGPoint(x: 12.4, y: 19.8))
            path.addCurve(
                to: CGPoint(x: 19.7, y: 12.4),
                control1: CGPoint(x: 16.3, y: 19.8), control2: CGPoint(x: 19.7, y: 17))
            path.addCurve(
                to: CGPoint(x: 13.2, y: 5),
                control1: CGPoint(x: 19.7, y: 8.5), control2: CGPoint(x: 16.8, y: 5.9))
            path.addLine(to: CGPoint(x: 13.2, y: 3))
            path.closeSubpath()
            return path
        case .faceted:
            var path = Path()
            path.addLines([
                CGPoint(x: 6.8, y: 3), CGPoint(x: 13.2, y: 3), CGPoint(x: 13.2, y: 5.2),
                CGPoint(x: 19.6, y: 10.6), CGPoint(x: 19.6, y: 14.8), CGPoint(x: 15.1, y: 19.8),
                CGPoint(x: 4.9, y: 19.8), CGPoint(x: 0.4, y: 14.8), CGPoint(x: 0.4, y: 10.6),
                CGPoint(x: 6.8, y: 5.2),
            ])
            path.closeSubpath()
            return path
        case .stopper:
            return Path(roundedRect: CGRect(x: 5.5, y: 0.3, width: 9, height: 2.7), cornerRadius: 1.25)
        }
    }
}

#Preview {
    HStack(spacing: 16) {
        ForEach(PotionStyle.allCases, id: \.self) { style in
            FlatPotionView(level: .full, color: .orange, emptyColor: .secondary, style: style)
            FlatPotionView(level: Level(percent: 12), color: .red, emptyColor: .secondary, style: style)
            FlatPotionView(level: .empty, color: .orange, emptyColor: .secondary, style: style)
        }
    }
    .frame(height: 20)
    .padding()
}
