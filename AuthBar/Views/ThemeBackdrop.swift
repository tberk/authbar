import SwiftUI

/// The moving picture a custom theme draws behind the account list and the lock screen.
enum Backdrop: Sendable {
    /// Falling columns of katakana and digits.
    case rain
    /// The scanlines of a CRT, with a faint band rolling down the screen.
    case scanlines
    /// A neon grid running to the horizon under a few stars.
    case grid

    /// Rain runs behind the whole lock screen, so the prompt is boxed to stay readable.
    var boxesLockPrompt: Bool { self == .rain }

    /// The opacity behind the accounts. The rain is made of characters, so it is the
    /// faintest: any stronger and it mixes with the names in front of it.
    var contentIntensity: Double {
        switch self {
        case .rain: 0.14
        case .scanlines, .grid: 0.24
        }
    }
}

/// The current theme's backdrop, or nothing if it has none. Decorative: it is
/// hidden from VoiceOver, takes no clicks and holds still under Reduce Motion.
struct ThemeBackdrop: View {
    /// Scales the opacity; lower it when the backdrop sits behind content.
    var intensity: Double = 1
    /// Stops the animation, e.g. while the panel is closed.
    var paused = false

    var body: some View {
        Group {
            switch Theme.backdrop {
            case .rain: MatrixRain(intensity: intensity, paused: paused)
            case .scanlines: Scanlines(intensity: intensity, paused: paused)
            case .grid: NeonGrid(intensity: intensity, paused: paused)
            case nil: EmptyView()
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private extension View {
    /// Advances `time` at `fps` while the backdrop is allowed to move.
    func backdropClock(_ time: Binding<TimeInterval>, fps: Double, paused: Bool) -> some View {
        task(id: paused) {
            guard !paused else { return }
            for await _ in MenuProofTicks.every(1 / fps) { time.wrappedValue = Date.timeIntervalSinceReferenceDate }
        }
    }
}

/// Falling columns of katakana and digits, some mirrored. Each column has a pale
/// leading glyph and a green trail that fades out behind it. Columns sit at two
/// depths: the far ones are smaller, dimmer and slower, which gives the rain depth
/// without crowding the content in front of it.
private struct MatrixRain: View {
    /// Scales every glyph's opacity; lower it when the rain sits behind content.
    var intensity: Double = 1
    /// Stops the animation, e.g. while the panel is closed.
    var paused = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var time = Date.timeIntervalSinceReferenceDate

    private static let glyphs = Array("ヲアウエオカキケコサシスセソタツテナニヌネハヒホマミムメモヤユラリワ012345789Z")
    private static let pitch: CGFloat = 18

    /// One of the two depths a column can fall at.
    private struct Layer {
        let fontSize: CGFloat, rowHeight: CGFloat, strength: Double, speed: ClosedRange<Double>
    }
    private static let near = Layer(fontSize: 13, rowHeight: 16, strength: 0.55, speed: 5.5...9)
    private static let far = Layer(fontSize: 10, rowHeight: 12, strength: 0.3, speed: 3...5)

    var body: some View {
        let fonts = [Self.near, Self.far].map { Theme.mono($0.fontSize, weight: .medium) }
        let trailColor = Theme.accentText, headColor = Theme.fg, glyphs = Self.glyphs
        return Canvas { context, size in
            func resolve(_ font: Font, _ color: Color) -> [GraphicsContext.ResolvedText] {
                glyphs.map { context.resolve(Text(String($0)).font(font).foregroundStyle(color)) }
            }
            let trails = fonts.map { resolve($0, trailColor) }
            let heads = fonts.map { resolve($0, headColor) }

            let columns = Int(size.width / Self.pitch) + 1
            for column in 0..<columns {
                // Fixed pseudo-random depth, speed, length and phase per column.
                let seed = (column &* 7919 &+ 13) % 97
                // Every third column or so is near; the rest fall further back.
                let depth = seed % 3 == 0 ? 0 : 1
                let layer = depth == 0 ? Self.near : Self.far
                // Some columns are empty so the rain never reads as a regular grid.
                guard seed % 5 != 1 else { continue }
                let maxRows = Int(size.height / layer.rowHeight) + 1
                let trail = max(6, maxRows * (25 + seed % 45) / 100)
                let span = layer.speed.upperBound - layer.speed.lowerBound
                let speed = layer.speed.lowerBound + span * Double(seed % 11) / 10 // rows per second
                let cycle = Double(maxRows + trail) * 1.3 // with a pause between drops
                let head = (time * speed + Double(seed) * 1.7).truncatingRemainder(dividingBy: cycle)
                let x = Self.pitch / 2 + CGFloat(column) * Self.pitch
                for row in 0..<maxRows {
                    let distance = head - Double(row)
                    guard distance >= 0, distance < Double(trail) else { continue }
                    let isHead = distance < 1
                    // Glyphs change now and then, each cell on its own beat; the head changes fastest.
                    let beat = Int((time + Double((row * 31 + column * 17) % 23) / 5) / (isHead ? 0.12 : 1.9))
                    let index = (seed + row * 3 + column * 5 + beat * 7) % glyphs.count
                    // Bright just behind the head, then falling off quickly, as phosphor does.
                    let fade = pow(1 - distance / Double(trail), 1.6)
                    var cell = context
                    cell.opacity = min(1, layer.strength * intensity * (isHead ? 2.6 : fade))
                    cell.translateBy(x: x, y: CGFloat(row) * layer.rowHeight + layer.rowHeight / 2)
                    if (index + column) % 3 == 0 { cell.scaleBy(x: -1, y: 1) }
                    cell.draw(trails[depth][index], at: .zero)
                    // The head is the pale colour laid over the green, so it stays a lit
                    // green-white even when the rain is faded behind content, not grey.
                    if isHead {
                        cell.opacity *= 0.7
                        cell.draw(heads[depth][index], at: .zero)
                    }
                }
            }
        }
        .backdropClock($time, fps: 20, paused: paused || reduceMotion)
    }
}

/// CRT scanlines with a soft band that rolls down the screen, as on a tube out of sync.
private struct Scanlines: View {
    var intensity: Double = 1
    var paused = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var time = Date.timeIntervalSinceReferenceDate

    private static let pitch: CGFloat = 3, bandHeight: CGFloat = 110, bandSpeed: Double = 38 // points per second

    var body: some View {
        Canvas { context, size in
            // The lines are faint to begin with, so they fade less than the other backdrops behind content.
            let strength = 0.5 + 0.5 * intensity
            var lines = Path()
            for y in stride(from: CGFloat(0), to: size.height, by: Self.pitch) {
                lines.addRect(CGRect(x: 0, y: y, width: size.width, height: 1))
            }
            context.fill(lines, with: .color(Theme.accent.opacity(0.035 * strength)))

            let travel = Double(size.height + Self.bandHeight)
            let top = CGFloat((time * Self.bandSpeed).truncatingRemainder(dividingBy: travel)) - Self.bandHeight
            let band = CGRect(x: 0, y: top, width: size.width, height: Self.bandHeight)
            let glow = Theme.accent.opacity(0.07 * strength)
            context.fill(Path(band), with: .linearGradient(Gradient(colors: [.clear, glow, .clear]),
                                                           startPoint: CGPoint(x: 0, y: band.minY),
                                                           endPoint: CGPoint(x: 0, y: band.maxY)))
        }
        .backdropClock($time, fps: 20, paused: paused || reduceMotion)
    }
}

/// A perspective grid that scrolls towards the viewer from a glowing horizon, under a few stars.
private struct NeonGrid: View {
    var intensity: Double = 1
    var paused = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var time = Date.timeIntervalSinceReferenceDate

    /// The horizon sits low, so the grid stays below the lock prompt.
    private static let horizon: CGFloat = 0.74
    private static let rows = 9, columns = 28, starCount = 36

    var body: some View {
        Canvas { context, size in
            let horizonY = size.height * Self.horizon
            let ground = size.height - horizonY
            let center = size.width / 2
            let line = Theme.accent, sky = Theme.accentText

            // Stars: fixed pseudo-random places, each twinkling on its own beat.
            for star in 0..<Self.starCount {
                let seed = Double((star &* 7919 &+ 31) % 997) / 997
                let seed2 = Double((star &* 6007 &+ 17) % 991) / 991
                let twinkle = 0.65 + 0.35 * sin(time * (0.6 + seed) + seed2 * 20)
                let side: CGFloat = seed2 > 0.8 ? 1.5 : 1
                let dot = CGRect(x: CGFloat(seed) * size.width, y: CGFloat(seed2) * (horizonY - 24), width: side, height: side)
                context.fill(Path(ellipseIn: dot), with: .color(sky.opacity((0.15 + 0.4 * seed) * twinkle * intensity)))
            }

            // The haze above the horizon and the horizon itself.
            let haze = CGRect(x: 0, y: horizonY - 70, width: size.width, height: 70)
            context.fill(Path(haze), with: .linearGradient(Gradient(colors: [.clear, line.opacity(0.22 * intensity)]),
                                                           startPoint: CGPoint(x: 0, y: haze.minY),
                                                           endPoint: CGPoint(x: 0, y: haze.maxY)))
            context.fill(Path(CGRect(x: 0, y: horizonY, width: size.width, height: 1)),
                         with: .color(sky.opacity(0.6 * intensity)))

            // Lines running away from the viewer meet at the middle of the horizon.
            var rails = Path()
            for column in -Self.columns...Self.columns {
                rails.move(to: CGPoint(x: center, y: horizonY))
                rails.addLine(to: CGPoint(x: center + CGFloat(column) * size.width / 5, y: size.height))
            }
            // Faded out towards the horizon, where they would crowd into a blur.
            let fade = GraphicsContext.Shading.linearGradient(
                Gradient(colors: [line.opacity(0), line.opacity(0.55 * intensity)]),
                startPoint: CGPoint(x: 0, y: horizonY), endPoint: CGPoint(x: 0, y: size.height))
            context.stroke(rails, with: fade, lineWidth: 1)

            // Lines across, closer together near the horizon, sliding towards the viewer.
            let phase = (time * 0.3).truncatingRemainder(dividingBy: 1)
            for row in 0..<Self.rows {
                let depth = (Double(row) + phase) / Double(Self.rows)
                let y = horizonY + ground * CGFloat(pow(depth, 2.4))
                context.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 1)),
                             with: .color(line.opacity(0.55 * depth * intensity)))
            }
        }
        .backdropClock($time, fps: 30, paused: paused || reduceMotion)
    }
}
