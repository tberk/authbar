import SwiftUI

/// The Appearance pane: the theme, the accent colour for the themes that take one, and the
/// icon in the menu bar.
struct AppearanceSettings: View {
    @Environment(AppModel.self) private var model

    /// The themes that follow the accent, then the ones with a fixed look. A new custom theme
    /// joins the second row, which has room for a few more.
    private static let plain = AppTheme.allCases.filter { $0.custom == nil }
    private static let custom = AppTheme.allCases.filter { $0.custom != nil }

    var body: some View {
        VStack(spacing: 18) {
            SettingsSection("Theme") {
                VStack(spacing: 0) {
                    themes(Self.plain, height: 74)
                        .accessibilityElement(children: .contain)
                        .accessibilityLabel("Theme")
                    ThemeDivider()
                    AccentRow()
                }
            }
            SettingsSection("Themes with their own colours") {
                themes(Self.custom, height: 58)
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel("Themes with their own colours")
            }
            MenuBarIconSettings()
        }
    }

    private func themes(_ themes: [AppTheme], height: CGFloat) -> some View {
        HStack(alignment: .top, spacing: 10) {
            ForEach(themes, id: \.self) { theme in
                PictureChoice(label: theme.label, isSelected: model.settings.theme == theme, height: height) {
                    model.settings.theme = theme
                } picture: {
                    ThemePicture(theme: theme)
                }
            }
        }
        .padding(12)
    }
}

/// The accent colour. Dimmed while a theme with its own colours is on, which ignores it.
private struct AccentRow: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let settings = model.settings
        SwatchRow(label: "Accent colour",
                  value: Theme.usesAccent ? settings.accent.label : String(localized: "For System, Light and Dark", comment: "Under “Accent colour” in Settings while a theme with its own colours is on: the themes that use the accent colour.")) {
            HStack(spacing: 5) {
                ForEach(AppAccent.allCases, id: \.self) { accent in
                    Swatch(label: accent.label, isSelected: Theme.usesAccent && settings.accent == accent) {
                        settings.accent = accent
                    } fill: {
                        if accent == .system {
                            // Match macOS shows every preset at once.
                            let presets = AppAccent.allCases.filter { $0 != .system && $0 != .graphite }.map(Theme.swatch(of:))
                            Circle().fill(AngularGradient(colors: presets + presets.prefix(1), center: .center))
                        } else {
                            Circle().fill(Theme.swatch(of: accent))
                        }
                    }
                }
            }
            .disabled(!Theme.usesAccent)
            .opacity(Theme.usesAccent ? 1 : 0.35)
        }
    }
}

/// A row of colours to pick from, with the name of the picked one under the label.
struct SwatchRow<Swatches: View>: View {
    let label: LocalizedStringResource
    let value: String
    @ViewBuilder let swatches: Swatches

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 1) {
                Text(label).font(Theme.font(13))
                Text(value).themeNote().lineLimit(1).minimumScaleFactor(0.8)
            }
            Spacer(minLength: 0)
            swatches
                .accessibilityElement(children: .contain)
                .accessibilityLabel(Text(label))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(minHeight: 52)
    }
}

/// A round colour to pick. Only a ring marks the selected one, so it shows on any fill.
struct Swatch<Fill: View>: View {
    let label: String
    let isSelected: Bool
    let select: () -> Void
    @ViewBuilder let fill: Fill

    var body: some View {
        Button(action: select) {
            fill
                .frame(width: 17, height: 17)
                .padding(3.5)
                .overlay { if isSelected { Circle().strokeBorder(Theme.fg, lineWidth: 2) } }
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .help(label)
        .accessibilityLabel(label)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
