import AppKit
import SwiftUI

/// Design tokens and the small shared pieces every AuthBar surface is built from.
/// Each colour resolves for the current light or dark appearance.
enum Theme {
    static let panelNS = dynamic(light: rgb(0xFCFCFE), dark: rgb(0x17181E))

    static let panel = Color(nsColor: panelNS)
    static let inset = color(light: rgb(0xEFF0F5), dark: rgb(0x22242C))
    static let tile = color(light: rgb(0xE7E8F0), dark: rgb(0x272A33))
    static let line = color(light: rgb(0x121428, 0.10), dark: rgb(0xFFFFFF, 0.10))
    static let hover = color(light: rgb(0x121428, 0.055), dark: rgb(0xFFFFFF, 0.07))

    static let fg = color(light: rgb(0x14151B), dark: rgb(0xF1F2F6))
    static let fg2 = color(light: rgb(0x4F5364), dark: rgb(0xB1B5C3))
    static let fg3 = color(light: rgb(0x676C7C), dark: rgb(0x9196A6))

    static let accent = color(light: rgb(0x4747E0), dark: rgb(0xA0A2FF))
    static let onAccent = color(light: rgb(0xFFFFFF), dark: rgb(0x101127))
    static let accentSoft = color(light: rgb(0x4747E0, 0.10), dark: rgb(0xA0A2FF, 0.16))

    static let warn = color(light: rgb(0xA84D08), dark: rgb(0xF6A94E))
    static let warnSoft = color(light: rgb(0xBE5A0A, 0.12), dark: rgb(0xF6A94E, 0.15))
    static let ok = color(light: rgb(0x0C7548), dark: rgb(0x56D6A0))
    static let okSoft = color(light: rgb(0x0C7548, 0.11), dark: rgb(0x56D6A0, 0.14))
    static let danger = color(light: rgb(0xB8262B), dark: rgb(0xFF8585))

    /// The camera surface stays dark in both appearances.
    static let camera = color(light: rgb(0x1B1C22), dark: rgb(0x0C0D11))
    static let viewfinder = Color(nsColor: rgb(0xA0A2FF))

    static func mono(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }

    private static func rgb(_ hex: UInt32, _ alpha: CGFloat = 1) -> NSColor {
        NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
    }

    private static func dynamic(light: NSColor, dark: NSColor) -> NSColor {
        NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
        }
    }

    private static func color(light: NSColor, dark: NSColor) -> Color {
        Color(nsColor: dynamic(light: light, dark: dark))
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
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(prominent ? Theme.onAccent : Theme.fg)
            .padding(.horizontal, 14)
            .frame(height: height)
            .background(prominent ? Theme.accent : Theme.inset, in: .rect(cornerRadius: 8))
            .overlay {
                if !prominent { RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.line) }
            }
            .opacity(isEnabled ? (configuration.isPressed ? 0.75 : 1) : 0.4)
            .contentShape(.rect(cornerRadius: 8))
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
            .font(.system(size: 14, weight: .medium))
            .foregroundStyle(Theme.fg2)
            .frame(width: 28, height: 28)
            .background(isHovered ? Theme.hover : .clear, in: .rect(cornerRadius: 8))
            .contentShape(.rect(cornerRadius: 8))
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
                        .font(.system(size: 12, weight: .semibold))
                        .lineLimit(1)
                        .fixedSize() // wider labels take more of the row instead of truncating
                        .foregroundStyle(foreground(isSelected))
                        .padding(.horizontal, 6)
                        .frame(maxWidth: .infinity, minHeight: 26, maxHeight: 26)
                        .background { if isSelected { selectedBackground } }
                        .contentShape(.rect(cornerRadius: 7))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(2)
        .background(tone == .neutral ? Theme.inset : Theme.panel, in: .rect(cornerRadius: 9))
        .overlay { RoundedRectangle(cornerRadius: 9).strokeBorder(Theme.line) }
    }

    private func foreground(_ isSelected: Bool) -> Color {
        guard isSelected else { return Theme.fg2 }
        return tone == .accent ? Theme.accent : Theme.fg
    }

    @ViewBuilder private var selectedBackground: some View {
        switch tone {
        case .neutral:
            RoundedRectangle(cornerRadius: 7).fill(Theme.panel)
                .overlay { RoundedRectangle(cornerRadius: 7).strokeBorder(Theme.line) }
                .shadow(color: .black.opacity(0.12), radius: 1, y: 1)
        case .accent:
            RoundedRectangle(cornerRadius: 7).fill(Theme.accentSoft)
                .overlay { RoundedRectangle(cornerRadius: 7).strokeBorder(Theme.accent) }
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
            .font(.system(size: 13))
            .foregroundStyle(Theme.fg)
            .padding(.horizontal, 10)
            .frame(height: height)
            .background(fill, in: .rect(cornerRadius: 8))
            .overlay {
                RoundedRectangle(cornerRadius: 8)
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
            Text(label).font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.fg2)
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
            .font(.system(size: 11, weight: .semibold))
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
            .background(Theme.inset, in: .rect(cornerRadius: 5))
            .overlay { RoundedRectangle(cornerRadius: 5).strokeBorder(Theme.line) }
    }
}

/// The neutral square with an account's initial.
struct MonogramTile: View {
    let title: String

    var body: some View {
        Text(title.trimmingCharacters(in: .whitespaces).prefix(1).uppercased())
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(Theme.fg2)
            .frame(width: 30, height: 30)
            .background(Theme.tile, in: .rect(cornerRadius: 9))
            .accessibilityHidden(true)
    }
}

extension View {
    /// Inset rounded card used to group related rows.
    func themeGroup() -> some View {
        background(Theme.inset, in: .rect(cornerRadius: 10))
            .overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(Theme.line) }
    }

    func themeNote() -> some View {
        font(.system(size: 11.5))
            .foregroundStyle(Theme.fg3)
            .fixedSize(horizontal: false, vertical: true)
    }

    func iconButtonChrome() -> some View { modifier(IconButtonChrome()) }
}

/// Hairline in the theme's separator colour.
struct ThemeDivider: View {
    var body: some View { Rectangle().fill(Theme.line).frame(height: 1) }
}
