import AppKit
import Observation
import SwiftUI

/// Design tokens and the small shared pieces every AuthBar surface is built from.
/// Each colour resolves for the current theme: light, dark or Matrix.
/// The appearance the user picked in Settings. `system` follows the Mac.
enum AppTheme: String, CaseIterable, Sendable {
    case system, light, dark, matrix

    var label: String {
        switch self {
        case .system: "System"
        case .light: "Light"
        case .dark: "Dark"
        case .matrix: "Matrix"
        }
    }
}

/// Observable holder for the current theme, so every view that reads a token
/// is redrawn when the theme changes.
@MainActor
@Observable
final class ThemeState {
    static let shared = ThemeState()
    var choice: AppTheme = .system
}

@MainActor
enum Theme {
    static var choice: AppTheme { ThemeState.shared.choice }

    /// Matrix: phosphor green on near-black, monospaced, squarer corners. Always dark.
    static var isMatrix: Bool { choice == .matrix }

    /// Switches the theme and the AppKit appearance behind it (menus, alerts, system controls).
    static func apply(_ theme: AppTheme) {
        ThemeState.shared.choice = theme
        NSApplication.shared.appearance = switch theme {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark, .matrix: NSAppearance(named: .darkAqua)
        }
    }

    static var panelNS: NSColor {
        isMatrix ? rgb(0x050B07) : dynamic(light: rgb(0xFCFCFE), dark: rgb(0x17181E))
    }

    static var panel: Color { Color(nsColor: panelNS) }
    static var inset: Color { color(light: rgb(0xEFF0F5), dark: rgb(0x22242C), matrix: rgb(0x0B150F)) }
    static var tile: Color { color(light: rgb(0xE7E8F0), dark: rgb(0x272A33), matrix: rgb(0x0E2015)) }
    static var line: Color { color(light: rgb(0x121428, 0.10), dark: rgb(0xFFFFFF, 0.10), matrix: rgb(0x00FF66, 0.18)) }
    static var hover: Color { color(light: rgb(0x121428, 0.055), dark: rgb(0xFFFFFF, 0.07), matrix: rgb(0x00FF66, 0.08)) }

    static var fg: Color { color(light: rgb(0x14151B), dark: rgb(0xF1F2F6), matrix: rgb(0xCFFFDD)) }
    static var fg2: Color { color(light: rgb(0x4F5364), dark: rgb(0xB1B5C3), matrix: rgb(0x86E0A2)) }
    static var fg3: Color { color(light: rgb(0x676C7C), dark: rgb(0x9196A6), matrix: rgb(0x62B77E)) }

    static var accent: Color { color(light: rgb(0x4747E0), dark: rgb(0xA0A2FF), matrix: rgb(0x00FF66)) }
    static var onAccent: Color { color(light: rgb(0xFFFFFF), dark: rgb(0x101127), matrix: rgb(0x02140A)) }
    static var accentSoft: Color { color(light: rgb(0x4747E0, 0.10), dark: rgb(0xA0A2FF, 0.16), matrix: rgb(0x00FF66, 0.14)) }

    static var warn: Color { color(light: rgb(0xA84D08), dark: rgb(0xF6A94E), matrix: rgb(0xFFB84A)) }
    static var warnSoft: Color { color(light: rgb(0xBE5A0A, 0.12), dark: rgb(0xF6A94E, 0.15), matrix: rgb(0xFFB84A, 0.14)) }
    static var ok: Color { color(light: rgb(0x0C7548), dark: rgb(0x56D6A0), matrix: rgb(0x9DFFC4)) }
    static var okSoft: Color { color(light: rgb(0x0C7548, 0.11), dark: rgb(0x56D6A0, 0.14), matrix: rgb(0x9DFFC4, 0.13)) }
    static var danger: Color { color(light: rgb(0xB8262B), dark: rgb(0xFF8585), matrix: rgb(0xFF7A7A)) }

    /// The camera surface stays dark in every appearance.
    static var camera: Color { color(light: rgb(0x1B1C22), dark: rgb(0x0C0D11), matrix: rgb(0x000000)) }
    static var viewfinder: Color { Color(nsColor: rgb(isMatrix ? 0x00FF66 : 0xA0A2FF)) }

    /// Text font. Matrix sets everything in the system monospaced face, half a point smaller.
    static func font(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        isMatrix ? .system(size: size - 0.5, weight: weight, design: .monospaced) : .system(size: size, weight: weight)
    }

    static func mono(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }

    /// Corner radius. Matrix caps every corner at 4 pt.
    static func radius(_ value: CGFloat) -> CGFloat { isMatrix ? min(value, 4) : value }

    private static func rgb(_ hex: UInt32, _ alpha: CGFloat = 1) -> NSColor {
        NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
    }

    private static func dynamic(light: NSColor, dark: NSColor) -> NSColor {
        NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
        }
    }

    private static func color(light: NSColor, dark: NSColor, matrix: NSColor) -> Color {
        Color(nsColor: isMatrix ? matrix : dynamic(light: light, dark: dark))
    }
}

// MARK: - Buttons

/// The 30 pt rounded button. `prominent` is the accent-filled default action.
struct ThemeButtonStyle: ButtonStyle {
    var prominent = false
    var height: CGFloat = 30
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.font(13, weight: .semibold))
            .foregroundStyle(prominent ? Theme.onAccent : Theme.fg)
            .padding(.horizontal, 14)
            .frame(height: height)
            .background(prominent ? Theme.accent : Theme.inset, in: .rect(cornerRadius: Theme.radius(8)))
            .overlay {
                if !prominent { RoundedRectangle(cornerRadius: Theme.radius(8)).strokeBorder(Theme.line) }
            }
            .opacity(isEnabled ? (configuration.isPressed ? 0.75 : 1) : 0.4)
            .contentShape(.rect(cornerRadius: Theme.radius(8)))
    }
}

extension ButtonStyle where Self == ThemeButtonStyle {
    static var theme: ThemeButtonStyle { ThemeButtonStyle() }
    static var themeProminent: ThemeButtonStyle { ThemeButtonStyle(prominent: true) }
}

/// 28 pt square hit area for a header icon, with a hover wash.
struct IconButtonChrome: ViewModifier {
    @State private var isHovered = false

    func body(content: Content) -> some View {
        content
            .font(Theme.font(14, weight: .medium))
            .foregroundStyle(Theme.fg2)
            .frame(width: 28, height: 28)
            .background(isHovered ? Theme.hover : .clear, in: .rect(cornerRadius: Theme.radius(8)))
            .contentShape(.rect(cornerRadius: Theme.radius(8)))
            .onHover { isHovered = $0 }
    }
}

// MARK: - Segmented control

struct SegmentedControl<Value: Hashable>: View {
    enum Tone { case neutral, accent }

    @Binding var selection: Value
    let options: [(value: Value, label: String)]
    var tone: Tone = .neutral

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.value) { option in
                let isSelected = option.value == selection
                Button { selection = option.value } label: {
                    Text(option.label)
                        .font(Theme.font(12, weight: .semibold))
                        .lineLimit(1)
                        .fixedSize() // wider labels take more of the row instead of truncating
                        .foregroundStyle(foreground(isSelected))
                        .padding(.horizontal, 6)
                        .frame(maxWidth: .infinity, minHeight: 26, maxHeight: 26)
                        .background { if isSelected { selectedBackground } }
                        .contentShape(.rect(cornerRadius: Theme.radius(7)))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(2)
        .background(tone == .neutral ? Theme.inset : Theme.panel, in: .rect(cornerRadius: Theme.radius(9)))
        .overlay { RoundedRectangle(cornerRadius: Theme.radius(9)).strokeBorder(Theme.line) }
    }

    private func foreground(_ isSelected: Bool) -> Color {
        guard isSelected else { return Theme.fg2 }
        if Theme.isMatrix { return Theme.onAccent }
        return tone == .accent ? Theme.accent : Theme.fg
    }

    @ViewBuilder private var selectedBackground: some View {
        switch tone {
        case _ where Theme.isMatrix:
            RoundedRectangle(cornerRadius: Theme.radius(7)).fill(Theme.accent)
        case .neutral:
            RoundedRectangle(cornerRadius: Theme.radius(7)).fill(Theme.panel)
                .overlay { RoundedRectangle(cornerRadius: Theme.radius(7)).strokeBorder(Theme.line) }
                .shadow(color: .black.opacity(0.12), radius: 1, y: 1)
        case .accent:
            RoundedRectangle(cornerRadius: Theme.radius(7)).fill(Theme.accentSoft)
                .overlay { RoundedRectangle(cornerRadius: Theme.radius(7)).strokeBorder(Theme.accent) }
        }
    }
}

// MARK: - Fields, groups and labels

/// Inset rounded field background with an accent ring while focused.
struct FieldChrome: ViewModifier {
    var isFocused: Bool
    var height: CGFloat = 34
    var fill: Color = Theme.inset

    func body(content: Content) -> some View {
        content
            .textFieldStyle(.plain)
            .font(Theme.font(13))
            .foregroundStyle(Theme.fg)
            .padding(.horizontal, 10)
            .frame(height: height)
            .background(fill, in: .rect(cornerRadius: Theme.radius(8)))
            .overlay {
                RoundedRectangle(cornerRadius: Theme.radius(8))
                    .strokeBorder(isFocused ? Theme.accent : Theme.line, lineWidth: isFocused ? 2 : 1)
            }
    }
}

/// A caption above a themed text field.
struct LabeledField<Field: View>: View {
    let label: String
    var note: String?
    @ViewBuilder var field: () -> Field
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(Theme.font(12, weight: .semibold)).foregroundStyle(Theme.fg2)
            field()
                .focused($isFocused)
                .modifier(FieldChrome(isFocused: isFocused))
            if let note { Text(note).themeNote() }
        }
    }
}

struct SectionLabel: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text.uppercased())
            .font(Theme.font(11, weight: .semibold))
            .tracking(0.5)
            .foregroundStyle(Theme.fg3)
            .accessibilityAddTraits(.isHeader)
    }
}

/// A keyboard key hint such as ↵ or esc.
struct KeyCap: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(Theme.mono(10.5))
            .foregroundStyle(Theme.fg2)
            .padding(.horizontal, 5)
            .frame(minWidth: 18, minHeight: 18, maxHeight: 18)
            .background(Theme.inset, in: .rect(cornerRadius: Theme.radius(5)))
            .overlay { RoundedRectangle(cornerRadius: Theme.radius(5)).strokeBorder(Theme.line) }
    }
}

/// The neutral square with an account's initial.
struct MonogramTile: View {
    let title: String

    var body: some View {
        Text(title.trimmingCharacters(in: .whitespaces).prefix(1).uppercased())
            .font(Theme.font(13, weight: .semibold))
            .foregroundStyle(Theme.fg2)
            .frame(width: 30, height: 30)
            .background(Theme.isMatrix ? .clear : Theme.tile, in: .rect(cornerRadius: Theme.radius(9)))
            .overlay {
                // Matrix draws the tile as an outline.
                if Theme.isMatrix { RoundedRectangle(cornerRadius: Theme.radius(9)).strokeBorder(Theme.line) }
            }
            .accessibilityHidden(true)
    }
}

extension View {
    /// Inset rounded card used to group related rows.
    func themeGroup() -> some View {
        background(Theme.inset, in: .rect(cornerRadius: Theme.radius(10)))
            .overlay { RoundedRectangle(cornerRadius: Theme.radius(10)).strokeBorder(Theme.line) }
    }

    func themeNote() -> some View {
        font(Theme.font(11.5))
            .foregroundStyle(Theme.fg3)
            .fixedSize(horizontal: false, vertical: true)
    }

    func iconButtonChrome() -> some View { modifier(IconButtonChrome()) }

    /// Phosphor glow, Matrix only. Kept to the codes so the rest stays readable.
    func themeGlow() -> some View {
        shadow(color: Theme.isMatrix ? Theme.accent.opacity(0.55) : .clear, radius: Theme.isMatrix ? 5 : 0)
    }
}

/// The system switch, or a squared one in Matrix.
struct ThemeSwitchStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        if Theme.isMatrix {
            HStack(spacing: 12) {
                configuration.label
                RoundedRectangle(cornerRadius: 3)
                    .fill(configuration.isOn ? Theme.onAccent : Theme.fg3)
                    .frame(width: 18, height: 18)
                    .padding(2)
                    .frame(width: 38, height: 22, alignment: configuration.isOn ? .trailing : .leading)
                    .background(configuration.isOn ? Theme.accent : Theme.tile, in: .rect(cornerRadius: 4))
                    .overlay {
                        if !configuration.isOn { RoundedRectangle(cornerRadius: 4).strokeBorder(Theme.line) }
                    }
            }
            .contentShape(.rect)
            .onTapGesture { configuration.isOn.toggle() }
            .accessibilityRepresentation { Toggle(configuration).toggleStyle(.switch) }
        } else {
            Toggle(configuration).toggleStyle(.switch)
        }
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

/// Fading columns of katakana behind the Matrix locked screen. Static and decorative.
struct MatrixRain: View {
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
                context.resolve(Text(String($0)).font(Theme.mono(12, weight: .regular)).foregroundStyle(Theme.accent))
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
        .task(id: paused || reduceMotion) {
            guard !(paused || reduceMotion) else { return }
            for await _ in MenuProofTicks.every(1.0 / 20) { time = Date.timeIntervalSinceReferenceDate }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Hairline in the theme's separator colour.
struct ThemeDivider: View {
    var body: some View { Rectangle().fill(Theme.line).frame(height: 1) }
}
