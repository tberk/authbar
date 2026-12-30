import Foundation
import Testing
@testable import AuthBar

/// Every custom theme has to stay readable: its text and icon colours keep a
/// WCAG contrast of at least 4.5:1 on the backgrounds they are drawn on.
struct CustomThemeTests {
    private static let themes = AppTheme.allCases.filter { $0.custom != nil }

    /// Foreground and background tokens that meet in the views.
    private typealias Token = KeyPath<ThemePalette, ThemeColor> & Sendable
    private static let pairs: [(name: String, text: Token, background: Token)] = [
        ("fg on panel", \.fg, \.panel),
        ("fg on window", \.fg, \.window),
        ("fg on surface", \.fg, \.surface),
        ("fg2 on panel", \.fg2, \.panel),
        ("fg2 on window", \.fg2, \.window),
        ("fg2 on surface", \.fg2, \.surface),
        ("fg2 on field", \.fg2, \.field),
        ("accentText on panel", \.accentText, \.panel),
        ("accentText on surface", \.accentText, \.surface),
        ("onAccent on accent", \.onAccent, \.accent),
        ("onAccent2 on accent", \.onAccent2, \.accent),
        ("segOnFg on segOn", \.segOnFg, \.segOn),
        ("onWarn on warn", \.onWarn, \.warn),
        ("warn on panel", \.warn, \.panel),
        ("warn on warnSoft", \.warn, \.warnSoft),
        ("ok on panel", \.ok, \.panel),
        ("ok on okSoft", \.ok, \.okSoft),
        ("expiring on panel", \.expiring, \.panel),
        ("danger on panel", \.danger, \.panel),
    ]

    /// The raw values are stored in user defaults, so renaming one would reset the user's pick.
    @Test func rawValuesAreStable() {
        #expect(AppTheme.allCases.map(\.rawValue)
            == ["system", "light", "dark", "oled", "matrix", "amber", "synthwave"])
    }

    @Test func onlyTheStandardThemesFollowTheAccent() {
        #expect(Self.themes == [.oled, .matrix, .amber, .synthwave])
        #expect([AppTheme.system, .light, .dark].allSatisfy { $0.custom == nil })
    }

    /// A gradient colours the codes, so each of its stops has to be readable as text.
    @Test(arguments: themes)
    func gradientIsReadable(theme: AppTheme) throws {
        let custom = try #require(theme.custom)
        for stop in custom.accentGradient ?? [] {
            #expect(stop.alpha == 1, "\(theme.label): gradient stops must be opaque")
            for background in [custom.palette.panel, custom.palette.surface] {
                let ratio = Self.contrast(stop, background)
                #expect(ratio >= 4.5, "\(theme.label): a gradient stop is \(ratio):1")
            }
        }
    }

    /// An outline colour writes the account's initial and its countdown, so it has to be readable as text.
    @MainActor @Test(arguments: themes)
    func outlineHuesAreReadable(theme: AppTheme) throws {
        let custom = try #require(theme.custom)
        guard let hues = custom.outlineHues else { return }
        #expect(hues.count == Theme.tileHues.count, "\(theme.label): every tint needs an outline colour")
        for hue in hues {
            #expect(hue.alpha == 1, "\(theme.label): outline colours must be opaque")
            for background in [custom.palette.panel, custom.palette.surface] {
                let ratio = Self.contrast(hue, background)
                #expect(ratio >= 4.5, "\(theme.label): an outline colour is \(ratio):1")
            }
        }
    }

    /// OLED pixels are off only in pure black, so nothing large may be a dark grey instead.
    @Test func oledIsPureBlack() {
        let palette = CustomTheme.oled.palette
        for color in [palette.panel, palette.window, palette.surface, palette.field, palette.okSoft, palette.camera] {
            #expect(color == 0x000000)
        }
    }

    @Test(arguments: themes)
    func textIsReadable(theme: AppTheme) throws {
        let palette = try #require(theme.custom).palette
        for pair in Self.pairs {
            let text = palette[keyPath: pair.text], background = palette[keyPath: pair.background]
            // A translucent colour has no contrast of its own, so these tokens must be opaque.
            #expect(text.alpha == 1 && background.alpha == 1, "\(theme.label): \(pair.name) must be opaque")
            let ratio = Self.contrast(text, background)
            #expect(ratio >= 4.5, "\(theme.label): \(pair.name) is \(ratio):1")
        }
    }

    /// A coloured menu bar icon must stay visible on both a light and a dark menu bar:
    /// WCAG's 3:1 for graphics, against white and against the dark menu bar.
    @Test(arguments: themes)
    func menuBarTintIsVisible(theme: AppTheme) throws {
        try Self.expectVisible(try #require(theme.custom).menuBarTint, theme.label)
    }

    @Test(arguments: AppAccent.allCases)
    func accentMenuBarTintIsVisible(accent: AppAccent) throws {
        try Self.expectVisible(accent.menuBarTint, accent.label)
    }

    private static func expectVisible(_ tint: MenuBarTint, _ name: String) throws {
        for (stops, background) in [(tint.light, ThemeColor(0xFFFFFF)), (tint.dark, ThemeColor(0x1E1E1E))] {
            try #require(!stops.isEmpty, "\(name): a menu bar tint needs a colour")
            for stop in stops {
                #expect(stop.alpha == 1, "\(name): menu bar colours must be opaque")
                let ratio = contrast(stop, background)
                #expect(ratio >= 3, "\(name): a menu bar colour is \(ratio):1")
            }
        }
    }

    @Test(arguments: themes)
    func appearanceIsFixed(theme: AppTheme) throws {
        let custom = try #require(theme.custom)
        #expect(theme.appearanceName == (custom.isDark ? .darkAqua : .aqua))
    }

    /// WCAG 2 contrast ratio between two opaque sRGB colours.
    private static func contrast(_ a: ThemeColor, _ b: ThemeColor) -> Double {
        let (lighter, darker) = (max(luminance(a), luminance(b)), min(luminance(a), luminance(b)))
        return (lighter + 0.05) / (darker + 0.05)
    }

    private static func luminance(_ color: ThemeColor) -> Double {
        func channel(_ shift: UInt32) -> Double {
            let value = Double((color.hex >> shift) & 0xFF) / 255
            return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * channel(16) + 0.7152 * channel(8) + 0.0722 * channel(0)
    }
}
