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
    /// Draws the accounts as outlines on a bare background. Each has a colour of its own from
    /// these, one for each of the tints in `Theme.tileHues`, for its monogram, countdown and selection.
    var outlineHues: [ThemeColor]?
    /// Stands in for the magnifier in the search field, e.g. a shell prompt.
    var searchPrompt: String?
    /// The moving picture behind the account list and the lock screen.
    var backdrop: Backdrop?
    /// A soft halo around the codes, the countdown and the selected account, like a lit tube.
    var glow: ThemeColor?
    /// Colours the codes, the countdown and the selection outline with a gradient, leading to trailing.
    var accentGradient: [ThemeColor]?
    /// Outlines the selected account instead of filling it with the accent.
    var outlinesSelection = false
    var countdown = CountdownStyle.ring
    /// The colours of the menu bar icon while "Colour icon" is on.
    var menuBarTint: MenuBarTint
    let palette: ThemePalette
}

/// How the time left on a code is drawn.
enum CountdownStyle: Sendable {
    /// A ring that empties around the seconds left.
    case ring
    /// A row of blocks that go out one by one, beside the seconds left.
    case segments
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

    var nsColor: NSColor {
        NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
    }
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
    /// Pure black for OLED screens, where black pixels are off. Grey hairlines and white
    /// do the work of fills, and the only colour is each account's own outline.
    static let oled = CustomTheme(
        isDark: true,
        isFlat: true,
        // Grey, blue, orange, teal, purple, indigo and red, as in `Theme.tileHues`.
        outlineHues: [0xD1D1D6, 0x5CABFF, 0xFFA85C, 0x3FD9C7, 0xC68CFF, 0x8F94FF, 0xFF766F],
        outlinesSelection: true,
        menuBarTint: MenuBarTint(light: [0x1D1D1F], dark: [0xFFFFFF]),
        palette: ThemePalette(
            panel: 0x000000,
            window: 0x000000,
            surface: 0x000000,
            field: 0x000000,
            fieldEdge: 0x2C2C2F,
            switchOff: 0x000000,
            line: 0x262629,
            edge: 0x353538,
            hover: ThemeColor(0xFFFFFF, 0.08),
            fg: 0xFFFFFF,
            fg2: 0x98989E,
            accent: 0xFFFFFF,
            onAccent: 0x000000,
            onAccent2: 0x4A4A4E,
            onAccentWash: ThemeColor(0x000000, 0.12),
            onAccentTrack: ThemeColor(0x000000, 0.16),
            accentText: 0xFFFFFF,
            focus: ThemeColor(0xFFFFFF, 0.22),
            segOn: 0x2C2C2F,
            segOnFg: 0xFFFFFF,
            button: 0x000000,
            buttonEdge: 0x3E3E42,
            warn: 0xFFC266,
            onWarn: 0x2A1D05,
            warnSoft: 0x1F1607,
            ok: 0x4FE07F,
            okSoft: 0x000000,
            expiring: 0xFFC266,
            danger: 0xFF8585,
            camera: 0x000000,
            viewfinder: 0xFFFFFF
        )
    )
}

extension CustomTheme {
    /// Phosphor green on near-black, monospaced, squarer corners, over digital rain.
    /// The codes and the selected account glow like a lit tube, and the selection
    /// is outlined, so the only solid green is a button or a switch.
    static let matrix = CustomTheme(
        isDark: true,
        isMonospaced: true,
        cornerCap: 3,
        isFlat: true,
        capitalizesHeadings: true,
        hasUniformTiles: true,
        searchPrompt: ">",
        backdrop: .rain,
        glow: ThemeColor(0x00FF41, 0.45),
        outlinesSelection: true,
        menuBarTint: MenuBarTint(light: [0x0B7A2C], dark: [0x2EFF62]),
        palette: ThemePalette(
            panel: 0x020703,
            window: 0x020703,
            surface: 0x061209,
            field: 0x08160C,
            fieldEdge: 0x16502A,
            switchOff: 0x08160C,
            line: 0x0F3018,
            edge: 0x16502A,
            hover: ThemeColor(0x00FF41, 0.08),
            // Pale like the leading glyph of a rain column, with the trail's green below it.
            fg: 0xCCFFD8,
            fg2: 0x4CC46A,
            accent: 0x00E83E,
            onAccent: 0x011A07,
            onAccent2: 0x043A12,
            onAccentWash: ThemeColor(0x000000, 0.16),
            onAccentTrack: ThemeColor(0x000000, 0.20),
            accentText: 0x2EFF62,
            focus: ThemeColor(0x00FF41, 0.25),
            segOn: 0x00E83E,
            segOnFg: 0x011A07,
            button: ThemeColor(0x000000, 0),
            buttonEdge: 0x1E7A3C,
            warn: 0xFFD24A,
            onWarn: 0x2A2408,
            warnSoft: 0x2A2408,
            ok: 0x8CFFAA,
            okSoft: 0x0B2B15,
            expiring: 0xFFD24A,
            danger: 0xFF7A7A,
            camera: 0x000000,
            viewfinder: 0x00FF41
        )
    )
}

extension CustomTheme {
    /// An amber phosphor monitor: one warm hue on near-black, monospaced, with a faint glow.
    static let amber = CustomTheme(
        isDark: true,
        isMonospaced: true,
        cornerCap: 2,
        isFlat: true,
        capitalizesHeadings: true,
        hasUniformTiles: true,
        searchPrompt: "$",
        backdrop: .scanlines,
        glow: ThemeColor(0xFFB000, 0.55),
        countdown: .segments,
        menuBarTint: MenuBarTint(light: [0x8F5300], dark: [0xFFB000]),
        palette: ThemePalette(
            panel: 0x0D0803,
            window: 0x0D0803,
            surface: 0x160E05,
            field: 0x1A1106,
            fieldEdge: 0x5A3A0C,
            switchOff: 0x1A1106,
            line: 0x3A2608,
            edge: 0x5A3A0C,
            hover: ThemeColor(0xFFB000, 0.10),
            fg: 0xFFD08A,
            fg2: 0xC08430,
            accent: 0xFFB000,
            onAccent: 0x1F1300,
            onAccent2: 0x4A2F00,
            onAccentWash: ThemeColor(0x000000, 0.16),
            onAccentTrack: ThemeColor(0x000000, 0.20),
            accentText: 0xFFBF3D,
            focus: ThemeColor(0xFFB000, 0.25),
            segOn: 0xFFB000,
            segOnFg: 0x1F1300,
            button: ThemeColor(0x000000, 0),
            buttonEdge: 0x7A5010,
            warn: 0xFFE27A,
            onWarn: 0x2A2005,
            warnSoft: 0x2A2005,
            ok: 0xFFE2A8,
            okSoft: 0x33210A,
            // Everything here is amber, so a code about to expire turns red instead.
            expiring: 0xFF6A3D,
            danger: 0xFF7A6B,
            camera: 0x000000,
            viewfinder: 0xFFB000
        )
    )

    /// 1980s neon: deep purple with a magenta-to-cyan gradient on the codes
    /// and a glowing outline around the selected account.
    static let synthwave = CustomTheme(
        isDark: true,
        capitalizesHeadings: true,
        hasUniformTiles: true,
        backdrop: .grid,
        glow: ThemeColor(0xFF3CAC, 0.6),
        accentGradient: [0xFF5CB8, 0xB98CFF, 0x4DE8FF],
        outlinesSelection: true,
        // The codes' magenta-to-cyan, deepened for a light menu bar.
        menuBarTint: MenuBarTint(light: [0xC2186F, 0x7136C9, 0x08758F], dark: [0xFF5CB8, 0xB98CFF, 0x4DE8FF]),
        palette: ThemePalette(
            panel: 0x140A26,
            window: 0x110822,
            surface: 0x1E1038,
            field: 0x24143F,
            fieldEdge: 0x3D2466,
            switchOff: 0x35215A,
            line: 0x34205A,
            edge: 0x4A2E7A,
            hover: ThemeColor(0xFF3CAC, 0.10),
            fg: 0xF4EBFF,
            fg2: 0xA994D6,
            accent: 0xFF4FA8,
            onAccent: 0x1C0A2B,
            onAccent2: 0x45123A,
            onAccentWash: ThemeColor(0x000000, 0.16),
            onAccentTrack: ThemeColor(0x000000, 0.20),
            accentText: 0x4DE8FF,
            focus: ThemeColor(0x4DE8FF, 0.30),
            segOn: 0x5B3A96,
            segOnFg: 0xFFFFFF,
            button: ThemeColor(0xFFFFFF, 0.08),
            buttonEdge: ThemeColor(0xFFFFFF, 0.10),
            warn: 0xFFD166,
            onWarn: 0x2A1D05,
            warnSoft: 0x3A2A14,
            ok: 0x5CF2B0,
            okSoft: 0x12382E,
            expiring: 0xFFD166,
            danger: 0xFF7A90,
            camera: 0x0A0514,
            viewfinder: 0x4DE8FF
        )
    )
}
