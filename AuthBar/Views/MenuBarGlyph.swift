import AppKit

/// The drawn menu bar icons that SF Symbols has no match for: a padlock whose
/// body carries a custom theme's motif. Each is a resolution-independent
/// template image, so the menu bar tints it like any other status item and it
/// stays crisp on every display.
///
/// The padlock is drawn on an 18×18 point canvas with the same stroke weight
/// and proportions as the `lock` symbol beside it in the picker.
enum MenuBarGlyph: Sendable {
    /// Digital rain: three columns of drops that fade towards the top.
    case rain
    /// A shell prompt and cursor, on a squarer padlock.
    case prompt
    /// A striped setting sun over the horizon.
    case sunset

    static let canvas = NSSize(width: 18, height: 18)

    func image(accessibilityDescription: String) -> NSImage {
        let image = NSImage(size: Self.canvas, flipped: false) { _ in
            draw()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = accessibilityDescription
        return image
    }

    // MARK: Drawing

    private static let stroke: CGFloat = 1.25
    /// The padlock body, outer edge, in canvas points (origin bottom left).
    private static let body = NSRect(x: 3, y: 1.5, width: 12, height: 9)
    /// The room inside the body's outline for a motif.
    private static let inner = body.insetBy(dx: stroke, dy: stroke)

    private func draw() {
        NSColor.black.setStroke()
        NSColor.black.setFill()
        drawPadlock(cornerRadius: self == .prompt ? 1.25 : 2.5)
        switch self {
        case .rain: drawRain()
        case .prompt: drawPrompt()
        case .sunset: drawSunset()
        }
    }

    private func drawPadlock(cornerRadius: CGFloat) {
        let inset = Self.stroke / 2
        let body = NSBezierPath(roundedRect: Self.body.insetBy(dx: inset, dy: inset),
                                xRadius: cornerRadius - inset, yRadius: cornerRadius - inset)
        body.lineWidth = Self.stroke
        body.stroke()

        // The shackle: two legs rising from the body into a half circle.
        let shackle = NSBezierPath()
        let radius: CGFloat = 3.25, centerX = Self.body.midX, legTop: CGFloat = 13.25
        shackle.move(to: NSPoint(x: centerX - radius, y: Self.body.maxY))
        shackle.line(to: NSPoint(x: centerX - radius, y: legTop))
        shackle.appendArc(withCenter: NSPoint(x: centerX, y: legTop), radius: radius,
                          startAngle: 180, endAngle: 0, clockwise: true)
        shackle.line(to: NSPoint(x: centerX + radius, y: Self.body.maxY))
        shackle.lineWidth = Self.stroke
        shackle.stroke()
    }

    /// Three columns, each a solid head with a trail that fades above it,
    /// staggered so they read as falling rather than as stripes.
    private func drawRain() {
        let columns: [(x: CGFloat, head: CGFloat, drops: Int)] = [(6, 4.9, 2), (9, 3.3, 3), (12, 5.7, 2)]
        for column in columns {
            for drop in 0..<column.drops {
                NSColor.black.withAlphaComponent(pow(0.5, CGFloat(drop))).setFill()
                NSBezierPath(rect: NSRect(x: column.x - 0.6, y: column.head + CGFloat(drop) * 1.9,
                                          width: 1.2, height: 1.3)).fill()
            }
        }
    }

    /// `>_`: a chevron and an underscore cursor.
    private func drawPrompt() {
        let chevron = NSBezierPath()
        chevron.move(to: NSPoint(x: 5.5, y: 7.75))
        chevron.line(to: NSPoint(x: 7.75, y: 6))
        chevron.line(to: NSPoint(x: 5.5, y: 4.25))
        chevron.lineWidth = 1.25
        chevron.lineCapStyle = .square
        chevron.stroke()
        NSBezierPath(rect: NSRect(x: 9, y: 3.6, width: 3.5, height: 1.25)).fill()
    }

    /// A half sun on the horizon, cut by stripes that widen towards the bottom.
    private func drawSunset() {
        let horizon = NSRect(x: Self.inner.minX + 0.75, y: 3.4, width: Self.inner.width - 1.5, height: 0.9)
        let center = NSPoint(x: Self.body.midX, y: horizon.maxY + 0.6)
        let radius: CGFloat = 3.4
        let sun = NSBezierPath()
        sun.move(to: NSPoint(x: center.x - radius, y: center.y))
        sun.appendArc(withCenter: center, radius: radius, startAngle: 180, endAngle: 0, clockwise: true)
        sun.close()
        NSGraphicsContext.saveGraphicsState()
        sun.addClip()
        // Bands of the sun between the stripes, bottom up.
        let bands: [ClosedRange<CGFloat>] = [0...0.8, 1.5...2.3, 2.8...radius]
        for band in bands {
            NSBezierPath(rect: NSRect(x: center.x - radius, y: center.y + band.lowerBound,
                                      width: radius * 2, height: band.upperBound - band.lowerBound)).fill()
        }
        NSGraphicsContext.restoreGraphicsState()
        NSBezierPath(rect: horizon).fill()
    }
}
