// Films the floating window's Potions being thrown, tapped, emptied and refilled, light
// and dark, as PNG frames. Run through scripts/record-throw.sh.
//
// The hand is scripted, but the Potions are the app's own: PotionMotion and WindowGlide
// move them and PotionRenderer draws them, one frame at a time, so the film is smooth
// however slow the Mac is.
import SwiftUI

/// In points. The window's sizes match FloatingPotionsView's.
let stage = CGSize(width: 560, height: 260)
let windowSize = CGSize(width: 294, height: 133)
let potionsBottom = 27.0
let potionHeight = 80.0
let pixels = 2.0
let filmRate = 20
let stepsPerFrame = 3
let seconds = 12.4

struct Bottle {
    let tool: Tool
    let window: Window
    /// Its middle, from the window's left edge.
    let middle: Double
    var motion: PotionMotion

    init(_ tool: Tool, _ window: Window, middle: Double, percent: Double) {
        self.tool = tool
        self.window = window
        self.middle = middle
        motion = PotionMotion(
            level: Level(percent: percent), shape: PotionShape(style: .standard, window: window)
        )
    }
}

func eased(_ x: Double) -> Double {
    let x = min(max(x, 0), 1)
    return x * x * (3 - 2 * x)
}

func between(_ a: CGPoint, _ b: CGPoint, _ share: Double) -> CGPoint {
    CGPoint(x: a.x + (b.x - a.x) * share, y: a.y + (b.y - a.y) * share)
}

/// The window and the pointer, following a fixed script.
struct Hand {
    /// Where the window's corner is.
    var origin = CGPoint(x: 24, y: 34)
    var pointer = CGPoint(x: 330, y: 20)
    /// Where the window was picked up, from its corner: the middle of Claude's 5h bottle.
    static let grip = CGPoint(x: 50, y: 60)
    var isHolding = false
    private var glide: WindowGlide?
    private var from = CGPoint.zero
    private var pointerFrom = CGPoint.zero

    init() {}

    mutating func step(at time: Double, by dt: Double) {
        let throwStart = 1.5, throwEnd = 1.85, catchAt = 4.0, setDown = 5.0
        let home = CGPoint(x: (stage.width - windowSize.width) / 2, y: 40)
        func gripped(_ corner: CGPoint) -> CGPoint {
            CGPoint(x: corner.x + Self.grip.x, y: corner.y + Self.grip.y)
        }
        switch time {
        case ..<throwStart:
            pointer = between(CGPoint(x: 330, y: 20), gripped(origin), eased((time - 0.4) / 0.8))
            from = origin
        case ..<throwEnd:
            // Faster and faster, then let go.
            isHolding = true
            let share = pow((time - throwStart) / (throwEnd - throwStart), 3)
            origin = CGPoint(x: from.x + 150 * share, y: from.y + 62 * share)
            pointer = gripped(origin)
        case ..<catchAt:
            if isHolding {
                isHolding = false
                let margins = FloatingPotionsView.margins
                let frame = CGRect(origin: origin, size: windowSize)
                glide = WindowGlide(
                    frame: frame,
                    potions: CGRect(
                        x: frame.minX + margins.leading, y: frame.minY,
                        width: frame.width - margins.leading - margins.trailing,
                        height: frame.height - margins.top
                    ),
                    velocity: CGVector(dx: 3 * 150 / 0.35, dy: 3 * 62 / 0.35),
                    screen: CGRect(origin: .zero, size: stage)
                )
                pointerFrom = pointer
            }
            glide?.step(by: dt)
            if let glide, !glide.isOver { origin = glide.origin }
            // Catches up with the window, once it has stopped.
            pointer = between(pointerFrom, gripped(origin), eased((time - 3.0) / 0.8))
            from = origin
        case ..<setDown:
            isHolding = true
            origin = between(from, home, eased((time - catchAt) / (setDown - catchAt)))
            pointer = gripped(origin)
        default:
            isHolding = false
            // To Codex's 5h bottle for a tap, then out of the way.
            let codex = CGPoint(x: home.x + 202, y: home.y + 60)
            pointer = time < 6.4
                ? between(gripped(home), codex, eased((time - 5.1) / 0.6))
                : between(codex, CGPoint(x: codex.x + 60, y: 14), eased((time - 6.4) / 0.6))
        }
    }
}

@MainActor func pill(_ level: Level, dark: Bool) -> CGImage? {
    let text = Text(level.text).font(.caption.weight(.semibold)).monospacedDigit().fixedSize()
        .foregroundStyle(dark ? Color.white : .black)
        .padding(.horizontal, 7).padding(.vertical, 2)
        .background(Color(white: dark ? 0.22 : 0.91), in: Capsule())
    let renderer = ImageRenderer(content: text)
    renderer.scale = pixels
    return renderer.cgImage
}

@MainActor func film(dark: Bool, to dir: String, renderer: PotionRenderer) {
    var bottles = [
        Bottle(.claude, .fiveHour, middle: 50.5, percent: 34),
        Bottle(.claude, .sevenDay, middle: 113.5, percent: 62),
        Bottle(.codex, .fiveHour, middle: 188.5, percent: 78),
        Bottle(.codex, .sevenDay, middle: 251.5, percent: 55),
    ]
    let side = potionHeight / PotionCanvas.bottle.height
    let canvas = CGSize(width: side, height: side * PotionCanvas.heightRatio)
    // Drawn larger and shrunk, as in the app.
    let detail = pixels * 2
    let target = renderer.makeTarget(
        width: Int((canvas.width * detail).rounded()), height: Int((canvas.height * detail).rounded())
    )!
    var hand = Hand()
    var time = 0.0
    let dt = 1.0 / Double(filmRate * stepsPerFrame)
    // Claude's 5h Level at these times.
    var levels: [(at: Double, percent: Double)] = [(6.9, 12), (7.9, 0), (9.6, 100)]
    var hasTapped = false

    for number in 0..<Int(Double(filmRate) * seconds) {
        for _ in 0..<stepsPerFrame {
            let old = hand.origin
            hand.step(at: time, by: dt)
            let moved = SIMD2(Double(hand.origin.x - old.x), Double(hand.origin.y - old.y))
            if let next = levels.first, time >= next.at {
                bottles[0].motion.change(to: Level(percent: next.percent))
                levels.removeFirst()
            }
            if !hasTapped, time >= 5.8 {
                bottles[2].motion.tap(onLeft: true)
                hasTapped = true
            }
            for index in bottles.indices {
                bottles[index].motion.carry(at: moved / (side * PotionCanvas.bottle.width * dt), for: dt)
                bottles[index].motion.step(by: dt)
            }
            time += dt
        }

        let context = CGContext(
            data: nil, width: Int(stage.width * pixels), height: Int(stage.height * pixels),
            bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        // GitHub's own page colours, so the film has no visible edge there.
        context.setFillColor(dark
            ? CGColor(srgbRed: 13 / 255, green: 17 / 255, blue: 23 / 255, alpha: 1)
            : CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: context.width, height: context.height))
        context.scaleBy(x: pixels, y: pixels)
        context.interpolationQuality = .high

        for bottle in bottles {
            let frame = PotionFrame(
                width: target.width, height: target.height, motion: bottle.motion,
                color: bottle.tool.defaultColor, effect: PotionStyle.standard.effects[0],
                isStale: false, isDark: dark
            )
            let middle = hand.origin.x + bottle.middle
            let bottom = hand.origin.y + potionsBottom
            if let image = renderer.draw(frame, into: target) {
                context.draw(image, in: CGRect(
                    x: middle - side / 2, y: bottom - side * PotionCanvas.bottle.minY,
                    width: canvas.width, height: canvas.height
                ))
            }
            // The app shows the Level of the bottle under the pointer.
            let halfWidth = bottle.window == .fiveHour ? 30.5 : 22.5
            let isPointedAt = abs(hand.pointer.x - middle) < halfWidth
                && hand.pointer.y > bottom && hand.pointer.y < bottom + potionHeight
            if isPointedAt, let label = pill(bottle.motion.level, dark: dark) {
                let size = CGSize(width: Double(label.width) / pixels, height: Double(label.height) / pixels)
                context.draw(label, in: CGRect(
                    x: middle - size.width / 2, y: bottom - 6 - size.height,
                    width: size.width, height: size.height
                ))
            }
        }

        let cursor = NSCursor.arrow
        if let arrow = cursor.image.cgImage(forProposedRect: nil, context: nil, hints: nil) {
            let size = cursor.image.size
            context.draw(arrow, in: CGRect(
                x: hand.pointer.x - cursor.hotSpot.x, y: hand.pointer.y - size.height + cursor.hotSpot.y,
                width: size.width, height: size.height
            ))
        }

        let rep = NSBitmapImageRep(cgImage: context.makeImage()!)
        let name = String(format: "%@/%@-%04d.png", dir, dark ? "dark" : "light", number)
        try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: name))
    }
}

_ = NSApplication.shared
guard let renderer = PotionRenderer.shared else { fatalError("needs a Mac with Metal") }
for dark in [false, true] { film(dark: dark, to: CommandLine.arguments[1], renderer: renderer) }
