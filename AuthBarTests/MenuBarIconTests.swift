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
    }
}
