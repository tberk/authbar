import SwiftUI

/// The Appearance pane: the theme and, for the themes that take one, the accent colour.
struct AppearanceSettings: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let settings = model.settings
        SettingsSection(note: "System follows your Mac. OLED, Matrix, Amber Terminal and Synthwave are always dark and keep their own colours.") {
            VStack(spacing: 0) {
                // Four to a row: the plain themes, then the ones with a style of their own.
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6, alignment: .top), count: 4),
                          spacing: 12) {
                    ForEach(AppTheme.allCases, id: \.self) { theme in
                        ThemeThumbnail(theme: theme, isSelected: settings.theme == theme) { settings.theme = theme }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.top, 14)
                .padding(.bottom, 10)
                .accessibilityElement(children: .contain)
                .accessibilityLabel("Theme")
                ThemeDivider()
                FormRow(label: "Accent colour") {
                    HStack(spacing: 7) {
                        ForEach(AppAccent.allCases, id: \.self) { accent in
                            AccentSwatch(accent: accent, isSelected: settings.accent == accent) { settings.accent = accent }
                        }
                    }
                    .disabled(!Theme.usesAccent)
                    .opacity(Theme.usesAccent ? 1 : 0.35)
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel("Accent colour")
                }
            }
        }
    }
}

/// A small picture of a theme: its background, two text bars and the selection colour.
/// System is split down the middle, light on the left and dark on the right.
private struct ThemeThumbnail: View {
    let theme: AppTheme
    let isSelected: Bool
    let select: () -> Void

    var body: some View {
        let preview = Theme.preview(of: theme)
        Button(action: select) {
            VStack(spacing: 7) {
                HStack(spacing: 0) {
                    preview.left
                    preview.right
                }
                .overlay(alignment: .topLeading) {
                    VStack(alignment: .leading, spacing: 6) {
                        Capsule().fill(preview.bar).frame(height: 6)
                        RoundedRectangle(cornerRadius: 3).fill(preview.selection).frame(height: 9)
                        Capsule().fill(preview.bar).frame(height: 6).padding(.trailing, 16)
                    }
                    .padding(.horizontal, 10)
                    .padding(.top, 11)
                }
                .frame(width: 84, height: 54)
                .clipShape(.rect(cornerRadius: 7))
                .overlay { RoundedRectangle(cornerRadius: 7).strokeBorder(Theme.edge) }
                .padding(3)
                .overlay {
                    if isSelected { RoundedRectangle(cornerRadius: 10).strokeBorder(Theme.accent, lineWidth: 2) }
                }
                Text(theme.label)
                    .font(Theme.font(12, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? Theme.fg : Theme.fg2)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8) // the monospaced themes set the longest name a little smaller
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(theme.label)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// A round swatch of an accent colour. Match macOS shows every preset at once.
private struct AccentSwatch: View {
    let accent: AppAccent
    let isSelected: Bool
    let select: () -> Void

    var body: some View {
        Button(action: select) {
            Group {
                if accent == .system {
                    let presets = AppAccent.allCases.filter { $0 != .system && $0 != .graphite }.map(Theme.swatch(of:))
                    Circle().fill(AngularGradient(colors: presets + presets.prefix(1), center: .center))
                } else {
                    Circle().fill(Theme.swatch(of: accent))
                }
            }
            .frame(width: 18, height: 18)
            .overlay { if isSelected { Circle().fill(.white).frame(width: 6, height: 6) } }
            .padding(3)
            .overlay { if isSelected { Circle().strokeBorder(Theme.fg2, lineWidth: 1.5) } }
            .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .help(accent.label)
        .accessibilityLabel(accent.label)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
