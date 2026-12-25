/// The colours that light a popover Potion, as sRGB red, green and blue from 0 to 1.
struct PotionPalette: Equatable, Sendable {
    /// In the order the style's shader reads them. Low poly has eight: the liquid's shadow,
    /// deep, body and light colours, its glow, its surface, then the glass's warm and cool
    /// edges. Smooth has four: deep, body, light and glint.
    let colors: [SIMD3<Float>]

    /// Each colour as 0xRRGGBB.
    fileprivate init(_ hexes: UInt32...) {
        colors = hexes.map { hex in
            SIMD3(Float(hex >> 16 & 0xFF), Float(hex >> 8 & 0xFF), Float(hex & 0xFF)) / 255
        }
    }

    private init(colors: [SIMD3<Float>]) {
        self.colors = colors
    }

    /// Part of the way to another palette of the same style: 0 is this one, 1 the other.
    func mixed(with other: PotionPalette, by amount: Double) -> PotionPalette {
        PotionPalette(colors: zip(colors, other.colors).map { $0 + ($1 - $0) * Float(amount) })
    }

    /// Every Potion's palette in a style when it's Low, whichever preset it uses, so Low
    /// always looks the same.
    static func low(_ style: PotionStyle) -> PotionPalette {
        switch style {
        case .smooth: PotionPalette(0x7A0618, 0xE5202C, 0xFF6A4A, 0xFFD2AE)
        case .lowPoly: PotionPalette(
            0x6A0A3C, 0x3B0838, 0xC0144E, 0xFF7A45, 0xFF2F55, 0xFF9F82, 0xFF9FB0, 0xFFC0A0)
        }
    }

    /// A smooth Potion's when it's Stale. The low-poly shader drains any palette instead.
    static let smoothStale = PotionPalette(0x6F655C, 0xA3978A, 0xC6BCAE, 0xE8E2D8)
}

extension PotionColor {
    /// The preset's palette for the popover's Potions, when not Low or Stale.
    func palette(_ style: PotionStyle) -> PotionPalette {
        switch style {
        case .smooth: smoothPalette
        case .lowPoly: lowPolyPalette
        }
    }

    private var smoothPalette: PotionPalette {
        switch self {
        case .amber: PotionPalette(0xB83A04, 0xFF8A0F, 0xFFC02E, 0xFFF0A8)
        case .teal: PotionPalette(0x065A78, 0x12BCCB, 0x66F0E2, 0xDCFFFA)
        case .rose: PotionPalette(0xA01850, 0xFF5F98, 0xFFA3BD, 0xFFE6EC)
        case .green: PotionPalette(0x03563F, 0x08B87C, 0x58F0A6, 0xDCFFE6)
        case .blue: PotionPalette(0x1230A8, 0x2F7DFF, 0x7CC4FF, 0xE2F5FF)
        case .violet: PotionPalette(0x45149C, 0x8F4DFF, 0xC79BFF, 0xF1E4FF)
        }
    }

    private var lowPolyPalette: PotionPalette {
        switch self {
        case .amber: PotionPalette(
            0xA83A06, 0xEE6F06, 0xFFA31F, 0xFFD84A, 0xFF951F, 0xFFD257, 0xFFD9A0, 0xFFE9B8)
        case .teal: PotionPalette(
            0x06405C, 0x0683A0, 0x14CFC4, 0x8DFFD8, 0x22D8E0, 0x6FF5E0, 0xA8F0EA, 0xC4FBFF)
        case .rose: PotionPalette(
            0x7A1450, 0xD02A78, 0xFF6FA6, 0xFFC2B0, 0xFF5C9C, 0xFFA6C8, 0xFFC6DC, 0xFFE0EA)
        case .green: PotionPalette(
            0x034536, 0x05915F, 0x14D890, 0xB4F56A, 0x1FE0A0, 0x6FF0B4, 0xA8F5D4, 0xC8FFF0)
        case .blue: PotionPalette(
            0x0C1F7A, 0x1A49D8, 0x4A90FF, 0x8FD0FF, 0x3F8CFF, 0x86B8FF, 0xB4CCFF, 0xA4E6FF)
        case .violet: PotionPalette(
            0x33108A, 0x6A26D8, 0xA45CFF, 0xE8A0FF, 0x8F52FF, 0xC79BFF, 0xD8BCFF, 0xC8DCFF)
        }
    }
}
