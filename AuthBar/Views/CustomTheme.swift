import AppKit

/// A theme with a fixed look of its own, such as Matrix. Unlike Light and Dark
/// it ignores the accent setting and always uses one appearance.
///
/// To add one: add a case to `AppTheme`, describe it here and return it from
/// `AppTheme.custom`. Settings, the screenshots and the contrast test pick it up
/// from there.
struct CustomTheme: Sendable {
    /// The AppKit appearance behind it, for menus, alerts and system controls.
    let isDark: Bool
    /// Sets all text in the system monospaced face, half a point smaller.
    var isMonospaced = false
    /// The largest corner radius, for a squarer look. `nil` keeps the standard corners.
    var cornerCap: CGFloat?
    /// Drops the soft shadows and outlines the switch instead.
    var isFlat = false
    /// Sets the small section headings in tracked capitals.
    var capitalizesHeadings = false
    /// Gives every account tile the same outlined look instead of a tint per account.
    var hasUniformTiles = false
    /// Stands in for the magnifier in the search field, e.g. a shell prompt.
    var searchPrompt: String?
    /// Draws falling glyphs behind the account list and the lock screen.
    var hasDigitalRain = false
    let palette: ThemePalette
}

/// One sRGB colour of a custom theme.
struct ThemeColor: Sendable, Equatable, ExpressibleByIntegerLiteral {
    let hex: UInt32
    let alpha: CGFloat

    init(_ hex: UInt32, _ alpha: CGFloat = 1) {
        self.hex = hex
        self.alpha = alpha
    }

    init(integerLiteral value: UInt32) { self.init(value) }
}

/// A custom theme's value for every colour token in `Theme`, where each is documented.
struct ThemePalette: Sendable {
    let panel: ThemeColor
    let window: ThemeColor
    let surface: ThemeColor
    let field: ThemeColor
    let fieldEdge: ThemeColor
    let switchOff: ThemeColor
    let line: ThemeColor
    let edge: ThemeColor
    let hover: ThemeColor

    let fg: ThemeColor
    let fg2: ThemeColor

    let accent: ThemeColor
    let onAccent: ThemeColor
    let onAccent2: ThemeColor
    let onAccentWash: ThemeColor
    let onAccentTrack: ThemeColor
    let accentText: ThemeColor
    let focus: ThemeColor

    let segOn: ThemeColor
    let segOnFg: ThemeColor
    let button: ThemeColor
    let buttonEdge: ThemeColor

    let warn: ThemeColor
    let onWarn: ThemeColor
    let warnSoft: ThemeColor
    let ok: ThemeColor
    let okSoft: ThemeColor
    let expiring: ThemeColor
    let danger: ThemeColor

    let camera: ThemeColor
    let viewfinder: ThemeColor
}

extension CustomTheme {
    /// Phosphor green on near-black, monospaced, squarer corners, over digital rain.
    static let matrix = CustomTheme(
        isDark: true,
        isMonospaced: true,
        cornerCap: 3,
        isFlat: true,
        capitalizesHeadings: true,
        hasUniformTiles: true,
        searchPrompt: ">",
        hasDigitalRain: true,
        palette: ThemePalette(
            panel: 0x040A06,
            window: 0x040A06,
            surface: 0x08130C,
            field: 0x0A160E,
            fieldEdge: 0x17522D,
            switchOff: 0x0A160E,
            line: 0x12381F,
            edge: 0x17522D,
            hover: ThemeColor(0x00E65C, 0.10),
            fg: 0xD2FFE0,
            fg2: 0x56C47E,
            accent: 0x00E65C,
            onAccent: 0x021A0A,
            onAccent2: 0x053D18,
            onAccentWash: ThemeColor(0x000000, 0.16),
            onAccentTrack: ThemeColor(0x000000, 0.20),
            accentText: 0x2BFF7E,
            focus: ThemeColor(0x00E65C, 0.25),
            segOn: 0x00E65C,
            segOnFg: 0x021A0A,
            button: ThemeColor(0x000000, 0),
            buttonEdge: 0x1F7A40,
            warn: 0xFFD24A,
            onWarn: 0x2A2408,
            warnSoft: 0x2A2408,
            ok: 0x2BFF7E,
            okSoft: 0x0D2B18,
            expiring: 0xFFD24A,
            danger: 0xFF7A7A,
            camera: 0x000000,
            viewfinder: 0x00E65C
        )
    )
}
