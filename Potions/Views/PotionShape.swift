import Foundation

/// Which bottle a popover Potion is: each style has a round-bellied one for the 5h Window
/// and a taller, narrower one for the 7d. The shaders draw them; this knows what the
/// motion needs: how high the liquid stands, and where the stopper comes to rest. Lengths
/// are in the shaders' units, where the 5h bottle is about 2 wide.
struct PotionShape: Hashable, Sendable {
    /// How the bottle looks.
    var style = PotionStyle.standard
    /// The Potion's Window.
    var window = Window.fiveHour

    /// Whether it's the tall 7d bottle.
    var isTall: Bool { window == .sevenDay }

    /// Where the stopper lies once it's off, on the ground beside the bottle.
    var stopperOnGround: StopperPose {
        switch (style, window) {
        case (.lowPoly, .fiveHour): StopperPose(x: -0.96, y: -1.90, tilt: -1.22, z: 0.72)
        case (.lowPoly, .sevenDay): StopperPose(x: -0.80, y: -1.79, tilt: -1.36, z: 0.56)
        case (.smooth, .fiveHour): StopperPose(x: -1.02, y: -1.91, tilt: -1.37, z: 0.72)
        case (.smooth, .sevenDay): StopperPose(x: -0.84, y: -1.80, tilt: -1.37, z: 0.56)
        }
    }

    /// The height of the liquid's surface that holds this share of the bottle's volume, so
    /// half a Level looks like half the liquid.
    func surface(at percent: Double) -> Double {
        let table = Self.surfaces[self] ?? []
        guard let first = table.first, let last = table.last else { return 0 }
        guard let upper = table.firstIndex(where: { $0.percent >= percent }) else { return last.height }
        guard upper > 0 else { return first.height }
        let (a, b) = (table[upper - 1], table[upper])
        return a.height + (b.height - a.height) * (percent - a.percent) / (b.percent - a.percent)
    }

    /// The percentage of the liquid that lies below each height, for every shape.
    private static let surfaces: [PotionShape: [(percent: Double, height: Double)]] = {
        var tables: [PotionShape: [(percent: Double, height: Double)]] = [:]
        for style in PotionStyle.allCases {
            for window in Window.allCases {
                let shape = PotionShape(style: style, window: window)
                tables[shape] = shape.measured()
            }
        }
        return tables
    }()

    private func measured() -> [(percent: Double, height: Double)] {
        let (floor, top) = liquidHeights
        let heights = Array(stride(from: floor, through: top, by: 0.01))
        var volume = 0.0
        let volumes = heights.map { height in
            defer { volume += pow(radius(at: height), 2) }
            return volume
        }
        let full = volumes[volumes.count - 1]
        return zip(volumes, heights).map { ($0 / full * 100, $1) }
    }

    /// The lowest point the liquid reaches, and its surface when the Potion is full.
    private var liquidHeights: (floor: Double, top: Double) {
        switch (style, window) {
        case (.lowPoly, .fiveHour): (-0.754, 0.50)
        case (.lowPoly, .sevenDay): (-0.683, 0.66)
        case (.smooth, .fiveHour): (-0.71, 0.62)
        case (.smooth, .sevenDay): (-0.704, 0.55)
        }
    }

    /// How far the liquid reaches from the middle at a height, from the inside of the
    /// shaders' bellies.
    private func radius(at y: Double) -> Double {
        /// Inside a flat face through (r, height), facing (out, up), behind the glass.
        func face(_ r: Double, _ height: Double, _ out: Double, _ up: Double, _ glass: Double) -> Double {
            r - ((y - height) * up + glass) / out
        }
        switch (style, window) {
        case (.lowPoly, .fiveHour):
            let glass = 0.085
            return max(0, min(
                face(1, -0.36, 0.796, -0.605, glass),
                face(1, -0.36, 0.985, 0.170, glass),
                face(0.90, 0.22, 0.754, 0.657, glass)
            ))
        case (.lowPoly, .sevenDay):
            let glass = 0.068
            return max(0, min(
                face(0.52, -0.64, 0.80, -0.60, glass),
                face(0.52, -0.64, 0.977, -0.214, glass),
                face(0.745, 0.39, 0.90, 0.436, glass),
                face(0.66, 0.565, 0.52, 0.854, glass)
            ))
        case (.smooth, .fiveHour):
            // A ball melted into a flat base over 0.42. Solving that blend for the radius:
            let base = 0.71 + y, blend = 0.42
            guard base > 0 else { return 0 }
            // How far inside the ball the melted surface lies at this height.
            let inset = base >= blend ? 0 : blend + base - 2 * sqrt(blend * base)
            return sqrt(max(0, pow(0.895 - inset, 2) - pow(1.05 * y, 2)))
        case (.smooth, .sevenDay):
            // A block with rounded corners, widening upward.
            let corner = 0.289
            let past = max(0, abs(y + 0.065) - (0.64 - corner))
            guard past < corner else { return 0 }
            return (0.57 - corner + sqrt(corner * corner - past * past)) * (1 + 0.20 * (y + 0.10))
        }
    }
}
