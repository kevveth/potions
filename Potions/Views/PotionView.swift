import SwiftUI

/// Draws one Potion: a bottle with liquid up to its Level, a waving surface, rising
/// bubbles and a glass highlight. All Potion drawing stays behind this view, so it
/// could be replaced (by a 3D version, say) without touching the rest.
///
/// When the Level falls, the liquid springs to its new height. When it rises, it
/// pours back in: usage within a Window only grows, so a Level rises only when its
/// Window has refilled.
struct PotionView: View {
    var level: Level
    var liquid: Color
    var glass: Color
    var lineWidth: CGFloat
    /// Fills the bottle behind the liquid, to hide whatever is underneath.
    var backing: Color
    /// Dims the liquid, because the Reading may no longer be right.
    var isStale: Bool
    /// The wave, bubbles and Level changes move only while this is true; otherwise
    /// one still frame is drawn.
    var isAnimated: Bool

    /// The Level as drawn, which follows `level` with an animation.
    @State private var shownPercent: Double
    @State private var isPouring = false
    /// Counts Level changes, so a finished pour can tell whether a newer change
    /// has started since.
    @State private var levelChanges = 0

    init(
        level: Level,
        liquid: Color,
        glass: Color = .secondary,
        lineWidth: CGFloat = 2,
        backing: Color = .clear,
        isStale: Bool = false,
        isAnimated: Bool = false
    ) {
        self.level = level
        self.liquid = liquid
        self.glass = glass
        self.lineWidth = lineWidth
        self.backing = backing
        self.isStale = isStale
        self.isAnimated = isAnimated
        _shownPercent = State(initialValue: level.percent)
    }

    var body: some View {
        GeometryReader { proxy in
            let corkHeight = proxy.size.height * 0.1

            VStack(spacing: 0) {
                RoundedRectangle(cornerRadius: corkHeight * 0.3)
                    .fill(glass)
                    .frame(width: proxy.size.width * 0.44, height: corkHeight)

                ZStack {
                    BottleShape().fill(backing)
                    BottleShape().fill(glass.opacity(0.15))
                    LiquidView(
                        percent: shownPercent,
                        color: liquid,
                        isPouring: isPouring,
                        isAnimated: isAnimated
                    )
                    .saturation(isStale ? 0.3 : 1)
                    .opacity(isStale ? 0.45 : 1)
                    HighlightShape()
                        .stroke(.white.opacity(0.4), style: StrokeStyle(
                            lineWidth: max(proxy.size.width * 0.05, 1), lineCap: .round
                        ))
                }
                .clipShape(BottleShape())
                .overlay {
                    BottleShape().stroke(
                        glass, style: StrokeStyle(lineWidth: lineWidth, lineJoin: .round)
                    )
                }
            }
        }
        .onChange(of: level) { old, new in
            levelChanges += 1
            // Nothing animates while the Potion is off screen: it jumps instead.
            guard isAnimated else {
                isPouring = false
                shownPercent = new.percent
                return
            }
            let isRefill = new.percent > old.percent
            let change = levelChanges
            isPouring = isRefill
            withAnimation(isRefill ? .pour : .levelSpring) {
                shownPercent = new.percent
            } completion: {
                // A later change owns the stream now, so leave it alone.
                if change == levelChanges { isPouring = false }
            }
        }
    }
}

private extension Animation {
    static let levelSpring = Animation.spring(duration: 0.9, bounce: 0.35)
    static let pour = Animation.easeInOut(duration: 1.8)
}

/// The liquid, its waving surface, bubbles and, while pouring, a stream from the
/// neck. Animatable, so SwiftUI redraws it at each step of a Level change.
private struct LiquidView: View, Animatable {
    var percent: Double
    var color: Color
    var isPouring: Bool
    var isAnimated: Bool

    nonisolated var animatableData: Double {
        get { percent }
        set { percent = newValue }
    }

    /// How far up the bottle a full Potion's liquid reaches (the rest is neck).
    private let fullHeight = 0.78

    var body: some View {
        TimelineView(.animation(paused: !isAnimated)) { timeline in
            // A fixed time when still, so still frames always look the same.
            let time = isAnimated ? timeline.date.timeIntervalSinceReferenceDate : 0
            Canvas { context, size in
                draw(in: context, size: size, time: time)
            }
        }
    }

    private func draw(in context: GraphicsContext, size: CGSize, time: TimeInterval) {
        let surface = size.height * (1 - fullHeight * percent / 100)
        let depth = size.height - surface
        // Rougher while pouring, and flatter when the liquid is too shallow to wave.
        let amplitude = min(size.height * 0.025 * (isPouring ? 2 : 1), depth / 2)

        if isPouring {
            let width = size.width * 0.12
            let stream = CGRect(x: (size.width - width) / 2, y: 0, width: width, height: surface)
            context.fill(Path(roundedRect: stream, cornerRadius: width / 2), with: .color(color))
        }
        guard depth > 0.5 else { return }

        context.fill(
            liquidPath(size: size, surface: surface, amplitude: amplitude, time: time),
            with: .color(color)
        )

        // Bubbles are too small to read in the menu bar.
        if size.width >= 30 {
            drawBubbles(in: context, size: size, surface: surface, time: time)
        }
    }

    /// Two sine waves drifting in opposite directions, so the surface never repeats
    /// in an obvious way.
    private func liquidPath(
        size: CGSize, surface: CGFloat, amplitude: CGFloat, time: TimeInterval
    ) -> Path {
        let wavelength = size.width * 0.9
        var path = Path()
        path.move(to: CGPoint(x: 0, y: size.height))
        for x in stride(from: 0, through: size.width, by: max(size.width / 40, 0.5)) {
            let angle = x / wavelength * 2 * .pi
            let wave = 0.7 * sin(angle + time * 2.2) + 0.3 * sin(2 * angle - time * 1.3)
            path.addLine(to: CGPoint(x: x, y: surface + amplitude * wave))
        }
        path.addLine(to: CGPoint(x: size.width, y: size.height))
        path.closeSubpath()
        return path
    }

    private func drawBubbles(
        in context: GraphicsContext, size: CGSize, surface: CGFloat, time: TimeInterval
    ) {
        /// A repeatable "random" number from 0 to 1, so each bubble keeps its own
        /// position, size and speed.
        func fraction(_ value: Double) -> Double { value - value.rounded(.down) }

        for index in 0..<7 {
            let seed = Double(index) + 1
            let speed = 0.18 + 0.14 * fraction(seed * 0.618)
            // 0 at the bottom of the bottle, 1 at the surface.
            let rise = fraction(time * speed + fraction(seed * 0.37))
            let radius = size.width * (0.022 + 0.022 * fraction(seed * 0.51))
            let x = size.width * (0.22 + 0.56 * fraction(seed * 0.73))
                + sin(time * 3 + seed) * size.width * 0.02
            let y = size.height - rise * (size.height - surface)
            guard y > surface + radius * 2 else { continue }

            let bubble = CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)
            context.fill(Path(ellipseIn: bubble), with: .color(.white.opacity(0.45 - 0.2 * rise)))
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

/// Light catching the glass: a curve down the left of the body and a short line on
/// the neck.
private struct HighlightShape: Shape {
    func path(in rect: CGRect) -> Path {
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * rect.width, y: rect.minY + y * rect.height)
        }

        var path = Path()
        path.move(to: point(0.17, 0.56))
        path.addQuadCurve(to: point(0.2, 0.84), control: point(0.11, 0.72))
        path.move(to: point(0.42, 0.06))
        path.addLine(to: point(0.42, 0.2))
        return path
    }
}

// MARK: - Previews

/// A popover-sized, animated Potion for previews.
private struct PotionPreview: View {
    var level: Level
    var isStale = false

    var body: some View {
        PotionView(
            level: level,
            liquid: Tool.claude.liquidColor(isLow: level.isLow),
            isStale: isStale,
            isAnimated: true
        )
        .frame(width: 76, height: 100)
        .padding()
    }
}

#Preview("Full") { PotionPreview(level: .full) }
#Preview("Low") { PotionPreview(level: Level(percent: 12)) }
#Preview("Stale") { PotionPreview(level: Level(percent: 60), isStale: true) }
#Preview("Empty") { PotionPreview(level: .empty) }

/// Buttons to watch the spring (Use 25%) and the pour (Refill).
private struct LevelChangesPreview: View {
    @State private var percent = 70.0

    var body: some View {
        VStack {
            PotionPreview(level: Level(percent: percent))
            HStack {
                Button("Use 25%") { percent = max(percent - 25, 0) }
                Button("Refill") { percent = 100 }
            }
        }
        .padding()
    }
}

#Preview("Level changes") { LevelChangesPreview() }
