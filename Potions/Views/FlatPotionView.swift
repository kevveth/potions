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
    private let fullHeight = 0.66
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

    static let size = CGSize(width: 16, height: 20)

    func path(in rect: CGRect) -> Path {
        drawn.applying(
            CGAffineTransform(translationX: rect.minX, y: rect.minY)
                .scaledBy(x: rect.width / Self.size.width, y: rect.height / Self.size.height)
        )
    }

    private var drawn: Path {
        switch self {
        case .round:
            // A ball with a short neck.
            var path = Path(ellipseIn: CGRect(x: 1, y: 5.8, width: 14, height: 14))
            path.addRect(CGRect(x: 5.3, y: 4.3, width: 5.4, height: 4))
            return path
        case .faceted:
            var path = Path()
            path.addLines([
                CGPoint(x: 5.3, y: 4.3), CGPoint(x: 10.7, y: 4.3), CGPoint(x: 10.7, y: 6.6),
                CGPoint(x: 15, y: 11.4), CGPoint(x: 15, y: 15.2), CGPoint(x: 11.6, y: 19.8),
                CGPoint(x: 4.4, y: 19.8), CGPoint(x: 1, y: 15.2), CGPoint(x: 1, y: 11.4),
                CGPoint(x: 5.3, y: 6.6),
            ])
            path.closeSubpath()
            return path
        case .stopper:
            return Path(roundedRect: CGRect(x: 4.1, y: 0.5, width: 7.8, height: 2.8), cornerRadius: 1.3)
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
