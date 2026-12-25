/// The colours that light a popover Potion, as sRGB red, green and blue from 0 to 1.
struct PotionPalette: Equatable, Sendable {
    /// In the order `PotionShader` reads them: the liquid's shadow, deep, body and light
    /// colours, its glow, its surface, then the glass's warm and cool edges.
    let colors: [SIMD3<Float>]

    /// Each colour as 0xRRGGBB.
    private init(_ hexes: UInt32...) {
        colors = hexes.map { hex in
            SIMD3(Float(hex >> 16 & 0xFF), Float(hex >> 8 & 0xFF), Float(hex & 0xFF)) / 255
        }
    }

    private init(colors: [SIMD3<Float>]) {
        self.colors = colors
    }

    /// Part of the way to another palette: 0 is this one, 1 the other.
    func mixed(with other: PotionPalette, by amount: Double) -> PotionPalette {
        PotionPalette(colors: zip(colors, other.colors).map { $0 + ($1 - $0) * Float(amount) })
    }

    /// Every Potion's palette when it's Low, whichever preset it uses, so Low always
    /// looks the same.
    static let low = PotionPalette(
        0x6A0A3C, 0x3B0838, 0xC0144E, 0xFF7A45, 0xFF2F55, 0xFF9F82, 0xFF9FB0, 0xFFC0A0)
}

extension PotionColor {
    /// The preset's palette for the popover's Potions, when not Low.
    var palette: PotionPalette {
        switch self {
        case .amber: .amber
        case .teal: .teal
        case .rose: .rose
        case .green: .green
        case .blue: .blue
        case .violet: .violet
        }
    }
}

private extension PotionPalette {
    static let amber = PotionPalette(
        0xA83A06, 0xEE6F06, 0xFFA31F, 0xFFD84A, 0xFF951F, 0xFFD257, 0xFFD9A0, 0xFFE9B8)
    static let teal = PotionPalette(
        0x06405C, 0x0683A0, 0x14CFC4, 0x8DFFD8, 0x22D8E0, 0x6FF5E0, 0xA8F0EA, 0xC4FBFF)
    static let rose = PotionPalette(
        0x7A1450, 0xD02A78, 0xFF6FA6, 0xFFC2B0, 0xFF5C9C, 0xFFA6C8, 0xFFC6DC, 0xFFE0EA)
    static let green = PotionPalette(
        0x034536, 0x05915F, 0x14D890, 0xB4F56A, 0x1FE0A0, 0x6FF0B4, 0xA8F5D4, 0xC8FFF0)
    static let blue = PotionPalette(
        0x0C1F7A, 0x1A49D8, 0x4A90FF, 0x8FD0FF, 0x3F8CFF, 0x86B8FF, 0xB4CCFF, 0xA4E6FF)
    static let violet = PotionPalette(
        0x33108A, 0x6A26D8, 0xA45CFF, 0xE8A0FF, 0x8F52FF, 0xC79BFF, 0xD8BCFF, 0xC8DCFF)
}
