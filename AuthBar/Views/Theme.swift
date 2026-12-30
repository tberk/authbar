import AppKit
import Observation
import SwiftUI

/// Design tokens and the small shared pieces every AuthBar surface is built from.
/// Each colour resolves for the current theme: light, dark or a custom theme's palette.
/// The appearance the user picked in Settings. `system` follows the Mac. The raw values are saved,
/// so `amber` keeps its name although the theme is now called Phosphor.
enum AppTheme: String, CaseIterable, Sendable {
    case system, light, dark, oled, matrix, amber, synthwave

    var label: String {
        switch self {
        case .system: String(localized: "System")
        case .light: String(localized: "Light")
        case .dark: String(localized: "Dark")
        case .oled: String(localized: "OLED", comment: "Theme name.")
        case .matrix: String(localized: "Matrix")
        case .amber: String(localized: "Phosphor", comment: "Theme name, after the glowing coating in old amber screens. Not translated.")
        case .synthwave: String(localized: "Synthwave")
        }
    }

    /// The fixed look of a custom theme. `nil` for the themes that follow the accent setting.
    var custom: CustomTheme? {
        switch self {
        case .system, .light, .dark: nil
        case .oled: .oled
        case .matrix: .matrix
        case .amber: .amber
        case .synthwave: .synthwave
        }
    }

    /// The AppKit appearance the theme runs in. `nil` follows the Mac.
    var appearanceName: NSAppearance.Name? {
        if let custom { return custom.isDark ? .darkAqua : .aqua }
        return switch self {
        case .light: .aqua
        case .dark: .darkAqua
        default: nil
        }
    }
}

/// The accent colour the user picked in Settings. `system` follows the Mac's own
/// accent, mapped to the closest of these. Custom themes ignore it.
enum AppAccent: String, CaseIterable, Sendable {
    case system, blue, purple, pink, orange, green, graphite

    var label: String {
        switch self {
        case .system: String(localized: "Match macOS", comment: "Accent colour choice: use the accent set in System Settings.")
        case .blue: String(localized: "Blue")
        case .purple: String(localized: "Purple")
        case .pink: String(localized: "Pink")
        case .orange: String(localized: "Orange")
        case .green: String(localized: "Green")
        case .graphite: String(localized: "Graphite")
        }
    }

    /// Hand-tuned so white text on the fill, and the text colour on every
    /// background of its appearance, keep a contrast of at least 4.5:1.
    fileprivate var palette: (fillLight: UInt32, fillDark: UInt32, textLight: UInt32, textDark: UInt32) {
        switch self {
        case .system, .blue: (0x0064E1, 0x0A64DC, 0x0058C8, 0x6CB4FF)
        case .purple: (0x8944C6, 0x8A48C8, 0x7A36B5, 0xCDA4FF)
        case .pink: (0xCF2A75, 0xCB2D74, 0xB61F65, 0xFF8FC1)
        case .orange: (0xB85000, 0xBA5200, 0x994300, 0xFFA85C)
        case .green: (0x1F7A38, 0x218039, 0x1B6B30, 0x6FDD8B)
        case .graphite: (0x62626A, 0x6A6A72, 0x56565D, 0xC4C4CB)
        }
    }

    /// A coloured menu bar icon in this accent: the text shade, which is tuned to
    /// stand out on a light and on a dark background.
    var menuBarTint: MenuBarTint {
        MenuBarTint(light: [ThemeColor(palette.textLight)], dark: [ThemeColor(palette.textDark)])
    }

    /// The preset closest to the accent set in System Settings › Appearance.
    @MainActor
    static func closestToSystem() -> AppAccent {
        guard let color = NSColor.controlAccentColor.usingColorSpace(.sRGB) else { return .blue }
        if color.saturationComponent < 0.15 { return .graphite }
        switch color.hueComponent * 360 {
        case 15..<70: return .orange // orange and yellow
        case 70..<170: return .green
        case 170..<260: return .blue
        case 260..<315: return .purple
        default: return .pink // pink and red
        }
    }
}

/// How the panel lays out the accounts. Tiles fit about twice as many as rows.
enum AppLayout: String, CaseIterable, Sendable {
    case tiles, list
}

/// How much room each account takes in the panel's list.
enum AppDensity: String, CaseIterable, Sendable {
    case comfortable, compact

    /// Compact puts the account name beside the issuer instead of under it.
    var rowHeight: CGFloat { self == .compact ? 34 : 46 }
    var tileSize: CGFloat { self == .compact ? 22 : 30 }
    var tileRadius: CGFloat { self == .compact ? 6 : 8 }
    var tileFontSize: CGFloat { self == .compact ? 11 : 13 }
    var codeFontSize: CGFloat { self == .compact ? 14.5 : 16 }
    var headerHeight: CGFloat { self == .compact ? 27 : 32 }
}

/// The icon shown in the menu bar: an SF Symbol, or one of the drawn glyphs
/// that match a custom theme.
enum MenuBarIcon: String, CaseIterable, Sendable {
    case shield, lock, key, halfShield, code, rain, prompt, sunset

    var label: String {
        switch self {
        case .shield: String(localized: "Shield with lock")
        case .lock: String(localized: "Lock")
        case .key: String(localized: "Key")
        case .halfShield: String(localized: "Shield")
        case .code: String(localized: "Code", comment: "Menu bar icon choice: a box with dots, standing for a one-time code.")
        case .rain: String(localized: "Lock with digital rain")
        case .prompt: String(localized: "Lock with terminal prompt")
        case .sunset: String(localized: "Lock with sunset")
        }
    }

    private enum Source {
        case symbol(String)
        case glyph(MenuBarGlyph)
    }

    private var source: Source {
        switch self {
        case .shield: .symbol("lock.shield")
        case .lock: .symbol("lock")
        case .key: .symbol("key")
        case .halfShield: .symbol("shield.lefthalf.filled")
        case .code: .symbol("ellipsis.rectangle")
        case .rain: .glyph(.rain)
        case .prompt: .glyph(.prompt)
        case .sunset: .glyph(.sunset)
        }
    }

    /// A template image, so the menu bar (or a view's foreground style) colours it.
    /// With `colors`, the icon is painted in them instead: one colour fills it, more
    /// run as a gradient from leading to trailing. With `badged`, a dot in the top
    /// trailing corner marks a development build; it takes the icon's colours.
    func image(accessibilityDescription: String, colors: [ThemeColor] = [], badged: Bool = false) -> NSImage? {
        let symbol: NSImage? = switch source {
        case let .symbol(name): NSImage(systemSymbolName: name, accessibilityDescription: accessibilityDescription)
        case let .glyph(glyph): glyph.image(accessibilityDescription: accessibilityDescription)
        }
        guard let symbol else { return nil }
        let template = badged ? Self.badge(symbol) : symbol
        template.isTemplate = true
        template.accessibilityDescription = accessibilityDescription
        guard !colors.isEmpty else { return template }

        let fill = colors.map(\.nsColor)
        let tinted = NSImage(size: template.size, flipped: false) { rect in
            template.draw(in: rect)
            // Paint only where the icon has ink, keeping its alpha (the rain's fading drops).
            NSGraphicsContext.current?.compositingOperation = .sourceAtop
            if fill.count == 1 {
                fill[0].setFill()
                rect.fill(using: .sourceAtop)
            } else {
                NSGradient(colors: fill)?.draw(in: rect, angle: 0)
            }
            return true
        }
        tinted.isTemplate = false
        tinted.accessibilityDescription = accessibilityDescription
        return tinted
    }

    /// The icon with a dot in its top trailing corner, set apart from the icon by
    /// a clear ring so it reads as a badge on any glyph.
    private static func badge(_ icon: NSImage) -> NSImage {
        let dotRadius: CGFloat = 2.25, gap: CGFloat = 1.25
        return NSImage(size: icon.size, flipped: false) { rect in
            icon.draw(in: rect)
            let center = NSPoint(x: rect.maxX - dotRadius, y: rect.maxY - dotRadius)
            func circle(_ radius: CGFloat) -> NSBezierPath {
                NSBezierPath(ovalIn: NSRect(x: center.x - radius, y: center.y - radius,
                                            width: radius * 2, height: radius * 2))
            }
            NSGraphicsContext.current?.compositingOperation = .destinationOut
            circle(dotRadius + gap).fill()
            NSGraphicsContext.current?.compositingOperation = .sourceOver
            NSColor.black.setFill()
            circle(dotRadius).fill()
            return true
        }
    }
}

/// The colours of a coloured menu bar icon. The menu bar turns light or dark
/// with the wallpaper, so each holds a set for either; more than one colour
/// draws a gradient.
struct MenuBarTint: Sendable, Equatable {
    /// On a light menu bar: dark enough to keep 3:1 against white.
    let light: [ThemeColor]
    /// On a dark menu bar: bright enough to keep 3:1 against near-black.
    let dark: [ThemeColor]

    func colors(isDark: Bool) -> [ThemeColor] { isDark ? dark : light }
}

/// The colours the user picked for the menu bar icon. Apart from `theme`, they don't depend on
/// the theme in use.
enum MenuBarIconColor: String, CaseIterable, Sendable {
    case monochrome, theme
    case blue, purple, pink, orange, green, graphite
    // OLED is missing because its icon is black or white, like Monochrome.
    case matrix, amber, synthwave

    static let automatic: [Self] = [.monochrome, .theme]
    static let plain = allCases.filter { $0.accent != nil }
    static let themed = allCases.filter { $0.custom != nil }

    /// The accent colour it stands for. Both use the same raw values, as for `custom`.
    var accent: AppAccent? { AppAccent(rawValue: rawValue) }
    /// The custom theme whose colours it borrows.
    var custom: CustomTheme? { AppTheme(rawValue: rawValue)?.custom }

    var label: String {
        switch self {
        case .monochrome: String(localized: "Monochrome", comment: "Menu bar icon colour choice: black or white, like the icons beside it.")
        case .theme: String(localized: "Match theme", comment: "Menu bar icon colour choice: the colours of the theme in use.")
        case .matrix, .amber, .synthwave: AppTheme(rawValue: rawValue)?.label ?? rawValue
        case .blue, .purple, .pink, .orange, .green, .graphite: accent?.label ?? rawValue
        }
    }

    /// `nil` leaves the icon monochrome. Match theme takes a custom theme's own colours and
    /// the accent colour everywhere else.
    @MainActor
    func tint(theme: AppTheme) -> MenuBarTint? {
        switch self {
        case .monochrome: nil
        case .theme: theme.custom?.menuBarTint ?? Theme.accentChoice.menuBarTint
        default: custom?.menuBarTint ?? accent?.menuBarTint
        }
    }
}

/// The colours of a picture of the panel in Settings.
struct MiniatureColors {
    let panel: Color
    let surface: Color
    let line: Color
    /// Account names.
    let text: Color
    let code: AnyShapeStyle
    let accent: AnyShapeStyle
    let onAccent: Color
    /// Three monograms, repeated down the list.
    let tiles: [Color]
    var outlinesSelection = false
    var cornerRadius: CGFloat = 3.5
}

/// Observable holder for the current look, so every view that reads a token
/// is redrawn when it changes.
@MainActor
@Observable
final class ThemeState {
    static let shared = ThemeState()
    var choice: AppTheme = .system
    var accent: AppAccent = .blue
    /// What `AppAccent.system` currently stands for.
    var systemAccent: AppAccent = .blue
    var density: AppDensity = .comfortable
}

@MainActor
enum Theme {
    static var choice: AppTheme { ThemeState.shared.choice }

    /// The accent in use, with `system` already resolved to a preset.
    static var accentChoice: AppAccent {
        let state = ThemeState.shared
        return state.accent == .system ? state.systemAccent : state.accent
    }

    static var density: AppDensity { ThemeState.shared.density }

    /// Changes whenever the panel has to be rebuilt from scratch.
    static var identity: String { "\(choice.rawValue).\(accentChoice.rawValue).\(density.rawValue)" }

    static func apply(accent: AppAccent) {
        ThemeState.shared.accent = accent
        refreshSystemAccent()
    }

    /// Re-reads the Mac's accent colour, for the Match macOS choice.
    static func refreshSystemAccent() {
        let closest = AppAccent.closestToSystem()
        if ThemeState.shared.systemAccent != closest { ThemeState.shared.systemAccent = closest }
    }

    static func apply(density: AppDensity) { ThemeState.shared.density = density }

    /// The custom theme in use, or `nil` in Light and Dark.
    static var custom: CustomTheme? { choice.custom }

    /// Custom themes bring their own accent and ignore the one picked in Settings.
    static var usesAccent: Bool { custom == nil }
    static var monospacesTitles: Bool { custom?.monospacesTitles ?? false }
    static var isFlat: Bool { custom?.isFlat ?? false }
    static var cornerCap: CGFloat? { custom?.cornerCap }
    static var capitalizesHeadings: Bool { custom?.capitalizesHeadings ?? false }
    static var hasUniformTiles: Bool { custom?.hasUniformTiles ?? false }
    /// The accounts are outlines in their own colours, without fills.
    static var outlinesAccounts: Bool { custom?.outlineHues != nil }
    static var searchPrompt: String? { custom?.searchPrompt }
    static var backdrop: Backdrop? { custom?.backdrop }
    static var outlinesSelection: Bool { custom?.outlinesSelection ?? false }
    static var countdown: CountdownStyle { custom?.countdown ?? .ring }
    static var glow: Color? { (custom?.glow).map { Color(nsColor: rgb($0)) } }

    /// The theme's gradient, if it has one.
    private static var accentGradient: AnyShapeStyle? {
        guard let stops = custom?.accentGradient else { return nil }
        return AnyShapeStyle(LinearGradient(colors: stops.map { Color(nsColor: rgb($0)) },
                                            startPoint: .leading, endPoint: .trailing))
    }

    /// A code on the panel: the text colour, or the theme's gradient.
    static var codeStyle: AnyShapeStyle { accentGradient ?? AnyShapeStyle(fg) }
    /// The countdown and the outline of a selected account: the accent text colour, or the theme's gradient.
    static var accentStyle: AnyShapeStyle { accentGradient ?? AnyShapeStyle(accentText) }
    /// The same for one account, which has its own colour in a theme that outlines the accounts.
    static func accentStyle(for title: String) -> AnyShapeStyle {
        outlinesAccounts ? AnyShapeStyle(tileColors(for: title).foreground) : accentStyle
    }

    /// Switches the theme and the AppKit appearance behind it (menus, alerts, system controls).
    static func apply(_ theme: AppTheme) {
        ThemeState.shared.choice = theme
        NSApplication.shared.appearance = theme.appearanceName.flatMap { NSAppearance(named: $0) }
    }

    /// The menu bar panel.
    static var panelNS: NSColor { nsColor(light: rgb(0xF6F6F8), dark: rgb(0x17171A), custom: \.panel) }

    /// The Add Account, Export and Settings windows, a shade deeper than the panel.
    static var windowNS: NSColor { nsColor(light: rgb(0xF2F2F5), dark: rgb(0x121214), custom: \.window) }

    static var panel: Color { Color(nsColor: panelNS) }
    static var window: Color { Color(nsColor: windowNS) }
    /// Grouped cards that sit on the panel or a window.
    static var surface: Color { color(light: rgb(0xFFFFFF), dark: rgb(0x222226), custom: \.surface) }
    /// Lifts a card off the background in Light. Dark backgrounds swallow shadows, so there the surface does it.
    static var cardShadow: Color {
        custom == nil ? Color(nsColor: dynamic(light: rgb(0x000000, 0.07), dark: rgb(0x000000, 0))) : .clear
    }
    /// Search field, segmented control track and other recessed controls.
    static var field: Color { color(light: rgb(0x000000, 0.055), dark: rgb(0xFFFFFF, 0.08), custom: \.field) }
    /// Track of a switch that is off.
    static var switchOff: Color { color(light: rgb(0x000000, 0.16), dark: rgb(0xFFFFFF, 0.2), custom: \.switchOff) }
    static var fieldEdge: Color { color(light: rgb(0x000000, 0), dark: rgb(0x000000, 0), custom: \.fieldEdge) }
    /// Hairlines between rows and around cards.
    static var line: Color { color(light: rgb(0x000000, 0.09), dark: rgb(0xFFFFFF, 0.10), custom: \.line) }
    /// A slightly stronger outline for tiles and key caps.
    static var edge: Color { color(light: rgb(0x000000, 0.12), dark: rgb(0xFFFFFF, 0.14), custom: \.edge) }
    static var hover: Color { color(light: rgb(0x000000, 0.055), dark: rgb(0xFFFFFF, 0.07), custom: \.hover) }

    static var fg: Color { Color(nsColor: fgNS) }
    static var fgNS: NSColor { nsColor(light: rgb(0x1D1D1F), dark: rgb(0xF5F5F7), custom: \.fg) }
    static var fg2: Color { color(light: rgb(0x58585D), dark: rgb(0xB0B0B6), custom: \.fg2) }

    /// Accent as a fill: the selected row and the default button.
    static var accent: Color {
        let p = accentChoice.palette
        return color(light: rgb(p.fillLight), dark: rgb(p.fillDark), custom: \.accent)
    }
    static var onAccent: Color { color(light: rgb(0xFFFFFF), dark: rgb(0xFFFFFF), custom: \.onAccent) }
    static var onAccent2: Color { color(light: rgb(0xFFFFFF, 0.88), dark: rgb(0xFFFFFF, 0.88), custom: \.onAccent2) }
    /// Tile and countdown track on an accent-filled row.
    static var onAccentWash: Color { color(light: rgb(0xFFFFFF, 0.22), dark: rgb(0xFFFFFF, 0.22), custom: \.onAccentWash) }
    static var onAccentTrack: Color { color(light: rgb(0xFFFFFF, 0.30), dark: rgb(0xFFFFFF, 0.30), custom: \.onAccentTrack) }
    /// Accent as text or an icon on the panel background.
    static var accentText: Color {
        let p = accentChoice.palette
        return color(light: rgb(p.textLight), dark: rgb(p.textDark), custom: \.accentText)
    }

    static var focus: Color {
        let p = accentChoice.palette
        return color(light: rgb(p.fillLight, 0.28), dark: rgb(p.textDark, 0.30), custom: \.focus)
    }

    static var segOn: Color { color(light: rgb(0xFFFFFF), dark: rgb(0x505056), custom: \.segOn) }
    static var segOnFg: Color { color(light: rgb(0x1D1D1F), dark: rgb(0xFFFFFF), custom: \.segOnFg) }
    static var button: Color { color(light: rgb(0xFFFFFF), dark: rgb(0xFFFFFF, 0.10), custom: \.button) }
    static var buttonEdge: Color { color(light: rgb(0x000000, 0.14), dark: rgb(0xFFFFFF, 0.08), custom: \.buttonEdge) }

    static var warn: Color { color(light: rgb(0x8F4300), dark: rgb(0xFFC266), custom: \.warn) }
    /// Text on a `warn` fill.
    static var onWarn: Color { color(light: rgb(0xFFFFFF), dark: rgb(0x2A1D05), custom: \.onWarn) }
    static var warnSoft: Color { color(light: rgb(0xFBEBD8), dark: rgb(0x3D2E14), custom: \.warnSoft) }
    static var ok: Color { color(light: rgb(0x1B6B30), dark: rgb(0x6FDD8B), custom: \.ok) }
    static var okSoft: Color { color(light: rgb(0xDDF3E2), dark: rgb(0x1C3A26), custom: \.okSoft) }
    /// A code in its last seconds. Amber would vanish next to an orange accent, so that one turns red.
    static var expiring: Color {
        if let palette = custom?.palette { return Color(nsColor: rgb(palette.expiring)) }
        return accentChoice == .orange ? danger : warn
    }
    static var danger: Color { color(light: rgb(0xB8262B), dark: rgb(0xFF8585), custom: \.danger) }

    /// The camera surface stays dark in every appearance.
    static var camera: Color { color(light: rgb(0x1B1C22), dark: rgb(0x0C0D11), custom: \.camera) }
    static var viewfinder: Color {
        Color(nsColor: custom.map { rgb($0.palette.viewfinder) } ?? rgb(accentChoice.palette.textDark))
    }

    /// Background and letter colours (light, then dark) for the account tiles.
    static let tileHues: [(UInt32, UInt32, UInt32, UInt32)] = [
        (0xE3E3E8, 0x3A3A3C, 0x3A3A3E, 0xE5E5EA), // grey
        (0xDCEAFE, 0x0B4FB3, 0x1C3558, 0x9CC7FF), // blue
        (0xFDE8D3, 0x8F4300, 0x4A2F14, 0xFFC08A), // orange
        (0xD8F1EE, 0x0B5F58, 0x173F3B, 0x8FE3DA), // teal
        (0xEFE2FB, 0x6B2BA8, 0x3A2553, 0xD9B3FF), // purple
        (0xE2E4FC, 0x3A3FB0, 0x272A5C, 0xB4B8FF), // indigo
        (0xFCE1E0, 0xA3211B, 0x4F2120, 0xFFAAA5), // red
    ]

    /// A tint for an account's tile. The same title always gets the same hue,
    /// so accounts are easy to tell apart at a glance. Some custom themes keep them all alike.
    static func tileColors(for title: String) -> (background: Color, foreground: Color) {
        if hasUniformTiles { return (surface, accentText) }
        // `hashValue` changes on every launch, so use a fixed hash.
        let hash = title.lowercased().unicodeScalars.reduce(UInt32(5381)) { ($0 &* 33) &+ $1.value }
        let index = Int(hash % UInt32(tileHues.count))
        if let outlineHues = custom?.outlineHues { return (.clear, Color(nsColor: rgb(outlineHues[index]))) }
        let hue = tileHues[index]
        return (Color(nsColor: dynamic(light: rgb(hue.0), dark: rgb(hue.2))),
                Color(nsColor: dynamic(light: rgb(hue.1), dark: rgb(hue.3))))
    }

    /// The colours of a theme's picture in Settings, whatever theme is active. Light and Dark
    /// follow the accent. `isDark` picks the half of System to draw; custom themes ignore it.
    static func miniature(of theme: AppTheme, isDark: Bool) -> MiniatureColors {
        func c(_ hex: UInt32, _ alpha: CGFloat = 1) -> Color { Color(nsColor: rgb(hex, alpha)) }
        func c(_ color: ThemeColor) -> Color { Color(nsColor: rgb(color)) }
        if let custom = theme.custom {
            let palette = custom.palette
            let gradient = custom.accentGradient.map { stops in
                AnyShapeStyle(LinearGradient(colors: stops.map { c($0) }, startPoint: .leading, endPoint: .trailing))
            }
            return MiniatureColors(
                panel: c(palette.panel), surface: c(palette.surface), line: c(palette.edge), text: c(palette.fg2),
                code: gradient ?? AnyShapeStyle(c(palette.fg)), accent: gradient ?? AnyShapeStyle(c(palette.accent)),
                onAccent: c(palette.onAccent),
                tiles: custom.outlineHues.map { $0[1...3].map { c($0) } } ?? Array(repeating: c(palette.accentText), count: 3),
                outlinesSelection: custom.outlinesSelection, cornerRadius: custom.cornerCap == nil ? 3.5 : 1.5)
        }
        // At this size the tiles need more colour than the ones in the panel.
        let accent = accentChoice.palette
        return isDark
            ? MiniatureColors(panel: c(0x17171A), surface: c(0x222226), line: c(0xFFFFFF, 0.10), text: c(0xB0B0B6),
                              code: AnyShapeStyle(c(0xF5F5F7)), accent: AnyShapeStyle(c(accent.fillDark)), onAccent: .white,
                              tiles: [c(0x9CC7FF), c(0xFFC08A), c(0x8FE3DA)])
            : MiniatureColors(panel: c(0xF6F6F8), surface: .white, line: c(0x000000, 0.10), text: c(0x8A8A90),
                              code: AnyShapeStyle(c(0x1D1D1F)), accent: AnyShapeStyle(c(accent.fillLight)), onAccent: .white,
                              tiles: [c(0x7FB2F5), c(0xF2B27A), c(0x7CCFC6)])
    }

    /// An accent's swatch in Settings: its fill in the current appearance.
    static func swatch(of accent: AppAccent) -> Color {
        let p = accent.palette
        return Color(nsColor: dynamic(light: rgb(p.fillLight), dark: rgb(p.fillDark)))
    }

    /// Text font: the system font in every theme.
    static func font(_ size: CGFloat, weight: Font.Weight = .regular) -> Font { .system(size: size, weight: weight) }

    /// Headings and initials. Some custom themes set them in the monospaced face, half a point smaller.
    static func titleFont(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        monospacesTitles ? mono(size - 0.5, weight: weight) : font(size, weight: weight)
    }

    static func mono(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }

    /// Corner radius, held to the theme's cap if it has one.
    static func radius(_ value: CGFloat) -> CGFloat { cornerCap.map { min(value, $0) } ?? value }

    private static func rgb(_ hex: UInt32, _ alpha: CGFloat = 1) -> NSColor {
        NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
    }

    private static func dynamic(light: NSColor, dark: NSColor) -> NSColor {
        NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
        }
    }

    private static func rgb(_ color: ThemeColor) -> NSColor { color.nsColor }

    /// A custom theme's own colour, or the light and dark pair everywhere else.
    private static func nsColor(light: NSColor, dark: NSColor, custom: KeyPath<ThemePalette, ThemeColor>) -> NSColor {
        if let palette = self.custom?.palette { return rgb(palette[keyPath: custom]) }
        return dynamic(light: light, dark: dark)
    }

    private static func color(light: NSColor, dark: NSColor, custom: KeyPath<ThemePalette, ThemeColor>) -> Color {
        Color(nsColor: nsColor(light: light, dark: dark, custom: custom))
    }
}

// MARK: - Buttons

/// The 28 pt push button. `prominent` is the accent-filled default action.
struct ThemeButtonStyle: ButtonStyle {
    var prominent = false
    /// A prominent button for a risky action: filled with the warning colour.
    var caution = false
    var height: CGFloat = 28
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        // A disabled button drops its fill: faded, the label on it would be unreadable.
        let isFilled = prominent && isEnabled
        configuration.label
            .font(Theme.font(13, weight: prominent ? .semibold : .regular))
            .foregroundStyle(isFilled ? (caution ? Theme.onWarn : Theme.onAccent) : isEnabled ? Theme.fg : Theme.fg2)
            .padding(.horizontal, prominent ? 14 : 12)
            .frame(height: height)
            .background(isFilled ? (caution ? Theme.warn : Theme.accent) : isEnabled ? Theme.button : Theme.field,
                        in: .rect(cornerRadius: Theme.radius(7)))
            .overlay {
                if !isFilled {
                    RoundedRectangle(cornerRadius: Theme.radius(7))
                        .strokeBorder(isEnabled ? Theme.buttonEdge : Theme.fieldEdge)
                }
            }
            .opacity(configuration.isPressed ? 0.75 : 1)
            .contentShape(.rect(cornerRadius: Theme.radius(7)))
    }
}

extension ButtonStyle where Self == ThemeButtonStyle {
    static var theme: ThemeButtonStyle { ThemeButtonStyle() }
    static var themeProminent: ThemeButtonStyle { ThemeButtonStyle(prominent: true) }
    static var themeCaution: ThemeButtonStyle { ThemeButtonStyle(prominent: true, caution: true) }
    /// The smaller button at the end of a form row.
    static var themeRow: ThemeButtonStyle { ThemeButtonStyle(height: 26) }
}

/// Just the label. Unlike `.plain`, it leaves a disabled label alone, for controls that dim themselves.
private struct BareButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { configuration.label }
}

/// 30 pt square hit area for a header icon, with a hover wash.
struct IconButtonChrome: ViewModifier {
    @State private var isHovered = false

    func body(content: Content) -> some View {
        content
            .font(Theme.font(14, weight: .medium))
            .foregroundStyle(Theme.fg2)
            .frame(width: 30, height: 30)
            .background(isHovered ? Theme.hover : .clear, in: .rect(cornerRadius: Theme.radius(8)))
            .contentShape(.rect(cornerRadius: Theme.radius(8)))
            .onHover { isHovered = $0 }
    }
}

// MARK: - Segmented control

struct SegmentedControl<Value: Hashable>: View {
    @Binding var selection: Value
    let options: [(value: Value, label: String)]
    /// Compact hugs its labels to sit at the end of a form row; otherwise the
    /// segments share the full width, as tabs.
    var compact = false
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        // Labels keep their full width while they fit. A translation too long
        // for that shrinks, and is cut short only as a last resort.
        ViewThatFits(in: .horizontal) {
            segments(shrinks: false)
            segments(shrinks: true)
        }
    }

    private func segments(shrinks: Bool) -> some View {
        let height: CGFloat = compact ? 22 : 26
        return HStack(spacing: 2) {
            ForEach(options, id: \.value) { option in
                let isSelected = option.value == selection
                Button { selection = option.value } label: {
                    // Sized by the semibold label, so selecting a segment never shifts the others.
                    Text(option.label)
                        .font(Theme.font(compact ? 12 : 12.5, weight: .semibold))
                        .hidden()
                        .overlay {
                            Text(option.label)
                                .font(Theme.font(compact ? 12 : 12.5, weight: isSelected ? .semibold : .regular))
                                .foregroundStyle(labelColor(isSelected: isSelected))
                        }
                        .lineLimit(1)
                        .minimumScaleFactor(shrinks ? 0.7 : 1)
                        .fixedSize(horizontal: !shrinks, vertical: true) // wider labels take more of the row
                        .padding(.horizontal, compact ? 10 : shrinks ? 3 : 6)
                        .frame(maxWidth: compact ? nil : .infinity, minHeight: height, maxHeight: height)
                        .background {
                            if isSelected {
                                if isEnabled {
                                    RoundedRectangle(cornerRadius: Theme.radius(5)).fill(Theme.segOn)
                                        .shadow(color: .black.opacity(Theme.isFlat ? 0 : 0.18), radius: 1, y: 1)
                                } else {
                                    RoundedRectangle(cornerRadius: Theme.radius(5)).strokeBorder(Theme.fg2.opacity(0.5))
                                }
                            }
                        }
                        .contentShape(.rect(cornerRadius: Theme.radius(5)))
                }
                .buttonStyle(BareButtonStyle())
                .accessibilityLabel(option.label)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(2)
        .background(Theme.field, in: .rect(cornerRadius: Theme.radius(7)))
        .overlay { RoundedRectangle(cornerRadius: Theme.radius(7)).strokeBorder(Theme.fieldEdge) }
    }

    /// A disabled control dims itself rather than being faded as a whole:
    /// fading the labels along with the fill behind them makes them unreadable.
    private func labelColor(isSelected: Bool) -> Color {
        guard isEnabled else { return isSelected ? Theme.fg2 : Theme.fg2.opacity(0.7) }
        return isSelected ? Theme.segOnFg : Theme.fg
    }
}

// MARK: - Forms, groups and labels

/// One row of a grouped form: the label (and an optional note) on the left, its control on the right.
struct FormRow<Control: View>: View {
    let label: LocalizedStringResource
    var note: LocalizedStringResource?
    @ViewBuilder var control: () -> Control

    var body: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 1) {
                Text(label).font(Theme.font(13))
                if let note { Text(note).themeNote() }
            }
            Spacer(minLength: 0)
            control()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(minHeight: note == nil ? 44 : 52)
    }
}

/// A form row whose control is a text field: label on the left, the value
/// (or its placeholder) right-aligned against the row's trailing edge.
struct FieldRow: View {
    let label: LocalizedStringResource
    @Binding var text: String
    /// Shown as it is. Pass a localized string, or an example that reads the
    /// same in every language.
    var placeholder = ""
    var isSecure = false
    var isMono = false
    /// VoiceOver name when it should say more than the visible label.
    var accessibilityName: LocalizedStringResource?
    var onSubmit: () -> Void = {}

    var body: some View {
        let font = isMono ? Theme.mono(13, weight: .regular) : Theme.font(13)
        HStack(spacing: 12) {
            Text(label).font(Theme.font(13)).fixedSize()
            // The system prompt ignores the trailing alignment, so it is blanked
            // and the placeholder is drawn as an overlay.
            let prompt = Text(verbatim: " ")
            Group {
                if isSecure {
                    SecureField(text: $text, prompt: prompt) { Text(accessibilityName ?? label) }
                } else {
                    TextField(text: $text, prompt: prompt) { Text(accessibilityName ?? label) }
                }
            }
            .labelsHidden()
            .textFieldStyle(.plain)
            .multilineTextAlignment(.trailing)
            .font(font)
            .foregroundStyle(Theme.fg)
            .onSubmit(onSubmit)
            .frame(maxWidth: .infinity)
            .overlay(alignment: .trailing) {
                if text.isEmpty {
                    Text(verbatim: placeholder).font(font).foregroundStyle(Theme.fg2.opacity(0.7)).lineLimit(1)
                        .allowsHitTesting(false).accessibilityHidden(true)
                }
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 44)
    }
}

/// The heading and one-line explanation at the top of a step.
struct StepHeading: View {
    let title: LocalizedStringResource
    var detail: LocalizedStringResource?

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(Theme.titleFont(17)).accessibilityAddTraits(.isHeader)
            if let detail { Text(detail).font(Theme.font(12.5)).foregroundStyle(Theme.fg2).fixedSize(horizontal: false, vertical: true) }
        }
        .padding(.horizontal, 4)
    }
}

/// The small heading above a group. Some custom themes set it in tracked capitals.
struct SectionLabel: View {
    let text: LocalizedStringResource
    var size: CGFloat = 12
    init(_ text: LocalizedStringResource, size: CGFloat = 12) {
        self.text = text
        self.size = size
    }

    var body: some View {
        Text(text)
            // Capitalised by the system for the user's language: Turkish, for
            // one, has its own capital of "i".
            .textCase(Theme.capitalizesHeadings ? .uppercase : nil)
            .font(Theme.titleFont(size))
            .tracking(Theme.capitalizesHeadings ? 0.6 : 0)
            .foregroundStyle(Theme.fg2)
            .accessibilityAddTraits(.isHeader)
    }
}

/// A keyboard key hint such as ↵ or esc.
struct KeyCap: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(Theme.font(10.5, weight: .medium))
            .foregroundStyle(Theme.fg2)
            .padding(.horizontal, 5)
            .frame(minWidth: 18, minHeight: 18, maxHeight: 18)
            .overlay { RoundedRectangle(cornerRadius: Theme.radius(4)).strokeBorder(Theme.edge) }
    }
}

/// The tinted square with an account's initial.
struct MonogramTile: View {
    let title: String
    var size: CGFloat = 30
    var cornerRadius: CGFloat = 8
    var fontSize: CGFloat = 13
    /// On an accent-filled row the tile becomes a translucent chip.
    var onAccent = false

    var body: some View {
        let colors = Theme.tileColors(for: title)
        let radius = Theme.radius(cornerRadius)
        Text(title.trimmingCharacters(in: .whitespaces).prefix(1).uppercased())
            .font(Theme.titleFont(fontSize))
            .foregroundStyle(onAccent ? Theme.onAccent : colors.foreground)
            .frame(width: size, height: size)
            .background(onAccent ? Theme.onAccentWash : colors.background, in: .rect(cornerRadius: radius))
            .overlay {
                // Uniform tiles have no tint to set them apart, so they are outlined.
                if Theme.hasUniformTiles && !onAccent { RoundedRectangle(cornerRadius: radius).strokeBorder(Theme.edge) }
                if Theme.outlinesAccounts { RoundedRectangle(cornerRadius: radius).strokeBorder(colors.foreground.opacity(0.45)) }
            }
            .accessibilityHidden(true)
    }
}

/// The checkmark that takes the monogram's place once a code is copied.
struct CopiedMark: View {
    let size: CGFloat
    let cornerRadius: CGFloat
    let fontSize: CGFloat

    var body: some View {
        let isBare = Theme.outlinesAccounts
        Image(systemName: "checkmark")
            .font(Theme.font(isBare ? fontSize + 4 : fontSize, weight: .bold))
            .foregroundStyle(isBare ? Theme.ok : Theme.okSoft)
            .frame(width: size, height: size)
            .background(isBare ? .clear : Theme.ok, in: .rect(cornerRadius: Theme.radius(cornerRadius)))
            .accessibilityHidden(true)
    }
}

extension View {
    /// Rounded card used to group related rows.
    func themeGroup() -> some View {
        background { RoundedRectangle(cornerRadius: Theme.radius(10)).fill(Theme.surface).cardShadow() }
            .overlay { RoundedRectangle(cornerRadius: Theme.radius(10)).strokeBorder(Theme.line) }
    }

    /// The soft shadow under a card in Light.
    func cardShadow() -> some View { shadow(color: Theme.cardShadow, radius: 1.5, y: 1) }

    func themeNote() -> some View {
        font(Theme.font(11.5))
            .foregroundStyle(Theme.fg2)
            .fixedSize(horizontal: false, vertical: true)
    }

    func iconButtonChrome() -> some View { modifier(IconButtonChrome()) }

    /// The halo of a theme that glows. Does nothing in the others.
    @ViewBuilder
    func themeGlow(_ isOn: Bool = true, radius: CGFloat = 4) -> some View {
        if isOn, let glow = Theme.glow { shadow(color: glow, radius: radius) } else { self }
    }
}

/// A 38×22 switch: accent track with a round white knob. Flat themes colour the
/// knob from the palette and outline the track.
struct ThemeSwitchStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        let isOn = configuration.isOn
        let knob: Color = Theme.isFlat ? (isOn ? Theme.onAccent : Theme.fg2) : .white
        HStack(spacing: 16) {
            configuration.label
            Circle()
                .fill(knob)
                .shadow(color: .black.opacity(Theme.isFlat ? 0 : 0.25), radius: 1, y: 1)
                .frame(width: 18, height: 18)
                .padding(2)
                .frame(width: 38, height: 22, alignment: isOn ? .trailing : .leading)
                .background(isOn ? Theme.accent : Theme.switchOff, in: .capsule)
                .overlay {
                    if Theme.isFlat, !isOn { Capsule().strokeBorder(Theme.edge) }
                }
                .animation(.easeOut(duration: 0.15), value: isOn)
        }
        .contentShape(.rect)
        .onTapGesture { configuration.isOn.toggle() }
        .accessibilityRepresentation { Toggle(configuration).toggleStyle(.switch) }
    }
}

/// Ticks from a main run-loop timer in `.common` modes. Unlike TimelineView,
/// it keeps ticking while a menu (e.g. the "..." menu) is tracking events.
/// Ticks land on whole multiples of `interval`, so a 1 s tick hits each second.
enum MenuProofTicks {
    static func every(_ interval: TimeInterval) -> AsyncStream<Void> {
        AsyncStream { continuation in
            let now = Date.timeIntervalSinceReferenceDate
            let first = Date(timeIntervalSinceReferenceDate: (now / interval).rounded(.down) * interval + interval)
            nonisolated(unsafe) let timer = Timer(fire: first, interval: interval, repeats: true) { _ in
                continuation.yield()
            }
            RunLoop.main.add(timer, forMode: .common)
            // Termination can arrive off the main thread; a timer must be
            // invalidated on the run loop it was scheduled on.
            continuation.onTermination = { _ in DispatchQueue.main.async { timer.invalidate() } }
        }
    }
}

/// Hairline in the theme's separator colour.
struct ThemeDivider: View {
    var body: some View { Rectangle().fill(Theme.line).frame(height: 1) }
}
