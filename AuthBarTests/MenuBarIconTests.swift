import AppKit
import Testing
@testable import AuthBar

@MainActor
struct MenuBarIconTests {
    /// Every icon draws, as a template so the menu bar can tint it, and at a
    /// size that fits the menu bar's 22 pt height.
    @Test(arguments: MenuBarIcon.allCases)
    func drawsATemplateImage(icon: MenuBarIcon) throws {
        let image = try #require(icon.image(accessibilityDescription: "AuthBar"))
        #expect(image.isTemplate)
        #expect(image.accessibilityDescription == "AuthBar")
        #expect(image.size.width > 0 && image.size.width <= 22 && image.size.height > 0 && image.size.height <= 22)
        // Drawn glyphs must leave marks: catch a drawing handler that paints nothing.
        let rep = try Self.render(image)
        let painted = (0..<36).flatMap { x in (0..<36).map { (x, $0) } }
            .filter { (rep.colorAt(x: $0.0, y: $0.1)?.alphaComponent ?? 0) > 0.5 }
        #expect(painted.count > 40)
    }

    /// A coloured icon is drawn as is, in its colours, keeping the glyph's shape and alpha.
    @Test(arguments: MenuBarIcon.allCases)
    func drawsInColour(icon: MenuBarIcon) throws {
        let image = try #require(icon.image(accessibilityDescription: "AuthBar", colors: [0xFF0000]))
        #expect(!image.isTemplate)
        #expect(image.accessibilityDescription == "AuthBar")
        let rep = try Self.render(image)
        var inked = 0
        for x in 0..<36 { for y in 0..<36 {
            guard let color = rep.colorAt(x: x, y: y)?.usingColorSpace(.sRGB), color.alphaComponent > 0.5 else { continue }
            inked += 1
            #expect(color.redComponent > 0.9 && color.greenComponent < 0.1 && color.blueComponent < 0.1)
        } }
        #expect(inked > 40)
    }

    @Test func noColoursKeepsTheTemplate() throws {
        #expect(try #require(MenuBarIcon.lock.image(accessibilityDescription: "AuthBar", colors: [])).isTemplate)
    }

    /// A development build's icon keeps its tint behaviour and carries a dot in the
    /// top trailing corner, set apart from the glyph by a clear ring.
    @Test(arguments: MenuBarIcon.allCases)
    func badgesADevelopmentBuild(icon: MenuBarIcon) throws {
        let plain = try #require(icon.image(accessibilityDescription: "AuthBar"))
        let image = try #require(icon.image(accessibilityDescription: "AuthBar development build", badged: true))
        #expect(image.isTemplate)
        #expect(image.size == plain.size)
        #expect(image.accessibilityDescription == "AuthBar development build")
        let rep = try Self.render(image)
        // render(_:) stretches the image to 36×36 pixels, with the origin at the top left.
        let scaleX = 36 / image.size.width, scaleY = 36 / image.size.height
        func alpha(trailing: CGFloat, top: CGFloat) -> CGFloat {
            let x = Int((image.size.width - trailing) * scaleX), y = Int(top * scaleY)
            return rep.colorAt(x: x, y: y)?.alphaComponent ?? 0
        }
        #expect(alpha(trailing: 2.25, top: 2.25) > 0.9, "the dot")
        #expect(alpha(trailing: 2.25 + 2.9, top: 2.25) < 0.1, "the ring to its leading side")
        #expect(alpha(trailing: 2.25, top: 2.25 + 2.9) < 0.1, "the ring below it")

        let coloured = try #require(icon.image(accessibilityDescription: "AuthBar", colors: [0xFF0000], badged: true))
        #expect(!coloured.isTemplate)
    }

    private static func render(_ image: NSImage) throws -> NSBitmapImageRep {
        let rep = try #require(NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 36, pixelsHigh: 36,
                                                bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                                colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        image.draw(in: NSRect(x: 0, y: 0, width: 36, height: 36))
        NSGraphicsContext.restoreGraphicsState()
        return rep
    }

    /// The raw values are stored in user defaults, so renaming one would reset the user's pick.
    @Test func rawValuesAreStable() {
        #expect(MenuBarIcon.allCases.map(\.rawValue)
            == ["shield", "lock", "key", "halfShield", "code", "rain", "prompt", "sunset"])
        #expect(MenuBarIconColor.allCases.map(\.rawValue)
            == ["monochrome", "theme", "blue", "purple", "pink", "orange", "green", "graphite",
                "matrix", "amber", "synthwave"])
    }

    // MARK: Icon colours

    /// Every colour is offered once, and stands for an accent colour or a custom theme.
    @Test func everyIconColourIsOffered() {
        #expect(MenuBarIconColor.automatic + MenuBarIconColor.plain + MenuBarIconColor.themed == MenuBarIconColor.allCases)
        #expect(MenuBarIconColor.plain.compactMap(\.accent) == AppAccent.allCases.filter { $0 != .system })
        // OLED's icon is black or white, which Monochrome already offers.
        #expect(MenuBarIconColor.themed.map(\.rawValue)
            == AppTheme.allCases.filter { $0.custom != nil && $0 != .oled }.map(\.rawValue))
        #expect(Set(MenuBarIconColor.allCases.map(\.label)).count == MenuBarIconColor.allCases.count)
    }

    /// A picked colour is the same in every theme. Only Match theme follows the theme.
    @Test(arguments: AppTheme.allCases)
    func iconColourDoesNotDependOnTheTheme(theme: AppTheme) {
        #expect(MenuBarIconColor.monochrome.tint(theme: theme) == nil)
        for color in MenuBarIconColor.plain { #expect(color.tint(theme: theme) == color.accent?.menuBarTint) }
        for color in MenuBarIconColor.themed { #expect(color.tint(theme: theme) == color.custom?.menuBarTint) }
        #expect(MenuBarIconColor.theme.tint(theme: theme) == theme.custom?.menuBarTint ?? Theme.accentChoice.menuBarTint)
    }

    /// Up to 1.4.0, "Colour icon" was a switch. The icon has to look the same after the update.
    @Test(arguments: [(Bool?.none, MenuBarIconColor.monochrome), (false, .monochrome), (true, .theme)])
    func keepsTheColourIconSwitch(wasOn: Bool?, expected: MenuBarIconColor) throws {
        let (theme, accent, density) = (Theme.choice, ThemeState.shared.accent, Theme.density)
        let suite = "AuthBarTests.menuBarIconColor.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer {
            defaults.removePersistentDomain(forName: suite)
            Theme.apply(theme)
            Theme.apply(accent: accent)
            Theme.apply(density: density)
        }
        if let wasOn { defaults.set(wasOn, forKey: "menuBarIconUsesColor") }
        let settings = AppSettings(defaults: defaults)
        #expect(settings.menuBarIconColor == expected)

        // Increase Contrast turns colour off without forgetting the pick.
        #expect(settings.effectiveMenuBarTint(increasesContrast: true) == nil)
        #expect(settings.effectiveMenuBarTint(increasesContrast: false) == expected.tint(theme: settings.theme))

        // A new pick is stored and wins over the old switch.
        var changes = 0
        settings.onMenuBarIconChange = { changes += 1 }
        settings.menuBarIconColor = .synthwave
        #expect(changes == 1)
        #expect(AppSettings(defaults: defaults).menuBarIconColor == .synthwave)
        settings.menuBarIconColor = .monochrome
        #expect(AppSettings(defaults: defaults).menuBarIconColor == .monochrome)
    }
}
