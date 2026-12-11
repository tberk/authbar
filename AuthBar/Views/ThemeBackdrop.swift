import SwiftUI

/// The moving picture a custom theme draws behind the account list and the lock screen.
enum Backdrop: Sendable {
    /// Falling columns of katakana.
    case rain
    /// The scanlines of a CRT, with a faint band rolling down the screen.
    case scanlines
    /// A neon grid running to the horizon under a few stars.
    case grid

    /// Rain runs behind the whole lock screen, so the prompt is boxed to stay readable.
    var boxesLockPrompt: Bool { self == .rain }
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

/// Falling columns of katakana.
private struct MatrixRain: View {
    /// Scales every glyph's opacity; lower it when the rain sits behind content.
    var intensity: Double = 1
    /// Stops the animation, e.g. while the panel is closed.
    var paused = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var time = Date.timeIntervalSinceReferenceDate

    private static let glyphs = Array("ヲアウエオカキケコサシスセソタツテナニヌネハヒホマミムメモヤユラリワ")
    private static let columnWidth: CGFloat = 14, rowHeight: CGFloat = 15, pitch: CGFloat = 28

    var body: some View {
        Canvas { context, size in
            let glyphs = Self.glyphs.map {
                context.resolve(Text(String($0)).font(Theme.mono(12, weight: .regular)).foregroundStyle(Theme.accentText))
            }
            let columns = Int(size.width / Self.pitch) + 1
            let maxRows = Int(size.height / Self.rowHeight) + 1
            for column in 0..<columns {
                // Fixed pseudo-random speed, length and phase per column.
                let seed = (column &* 7919 &+ 13) % 97
                let trail = max(6, maxRows * (30 + seed % 50) / 100)
                let speed = 3.5 + Double(seed % 7) * 0.9 // rows per second
                let strength = (0.24 + Double(seed % 5) * 0.07) * intensity
                let cycle = Double(maxRows + trail)
                let head = (time * speed + Double(seed) * 1.7).truncatingRemainder(dividingBy: cycle)
                for row in 0..<maxRows {
                    // Brightest at the falling head, fading up the trail behind it.
                    let distance = head - Double(row)
                    guard distance >= 0, distance < Double(trail) else { continue }
                    let fade = 1 - distance / Double(trail)
                    // Glyphs change now and then, each cell on its own beat.
                    let beat = Int((time + Double((row * 31 + column * 17) % 23) / 5) / 2.3)
                    let glyph = glyphs[(seed + row * 3 + column * 5 + beat * 7) % glyphs.count]
                    var layer = context
                    layer.opacity = min(1, strength * fade * (distance < 1 ? 1.6 : 1))
                    layer.draw(glyph, at: CGPoint(x: 10 + CGFloat(column) * Self.pitch + Self.columnWidth / 2,
                                                  y: CGFloat(row) * Self.rowHeight + Self.rowHeight / 2))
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
            context.fill(lines, with: .color(Theme.accent.opacity(0.055 * strength)))

            let travel = Double(size.height + Self.bandHeight)
            let top = CGFloat((time * Self.bandSpeed).truncatingRemainder(dividingBy: travel)) - Self.bandHeight
            let band = CGRect(x: 0, y: top, width: size.width, height: Self.bandHeight)
            let glow = Theme.accent.opacity(0.09 * strength)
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
