import SwiftUI

/// The menu bar icon in the Appearance pane: how it looks in the menu bar, its shape and its colours.
struct MenuBarIconSettings: View {
    @Environment(AppModel.self) private var model
    @State var increasesContrast = NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast

    var body: some View {
        @Bindable var settings = model.settings
        let tint = settings.effectiveMenuBarTint(increasesContrast: increasesContrast)
        let isColourOff = tint == nil && settings.effectiveMenuBarTint(increasesContrast: false) != nil
        // Without this, choosing a colour would seem to do nothing.
        let note: LocalizedStringResource = "The icon stays black or white while Increase Contrast is on in System Settings."
        SettingsSection("Menu bar icon", note: isColourOff ? note : nil) {
            VStack(spacing: 0) {
                MenuBarPicture(icon: settings.menuBarIcon, tint: tint).padding(12)
                ThemeDivider()
                FormRow(label: LocalizedStringResource("Icon", comment: "Settings row: which icon AuthBar shows in the menu bar.")) {
                    MenuBarIconPicker(selection: $settings.menuBarIcon)
                }
                ThemeDivider()
                SwatchRow(label: LocalizedStringResource("Icon colour", comment: "Settings row: the colours of AuthBar’s icon in the menu bar."),
                          value: settings.menuBarIconColor.label) {
                    HStack(spacing: 2) {
                        swatches(MenuBarIconColor.automatic)
                        separator
                        swatches(MenuBarIconColor.plain)
                        separator
                        swatches(MenuBarIconColor.themed)
                    }
                }
            }
        }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(
            for: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification)) { _ in
            increasesContrast = NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
        }
    }

    private func swatches(_ colors: [MenuBarIconColor]) -> some View {
        ForEach(colors, id: \.self) { color in
            Swatch(label: color.label, isSelected: model.settings.menuBarIconColor == color) {
                model.settings.menuBarIconColor = color
            } fill: {
                MenuBarIconColorDot(color: color)
            }
        }
    }

    private var separator: some View {
        Rectangle().fill(Theme.line).frame(width: 1, height: 16).padding(.horizontal, 2)
    }
}

/// The fill of an icon colour's swatch.
private struct MenuBarIconColorDot: View {
    let color: MenuBarIconColor
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        if color == .monochrome {
            HStack(spacing: 0) { Color.white; Color.black }
                .clipShape(.circle)
                .overlay { Circle().strokeBorder(Color(white: 0.5)) }
        } else if color == .theme {
            // A palette rather than a plain colour, which would look like one of the others.
            Circle().fill(Theme.field)
                .overlay { Circle().strokeBorder(Theme.edge) }
                .overlay {
                    if let tint = color.tint(theme: model.settings.theme) {
                        Image(systemName: "paintpalette.fill")
                            .font(.system(size: 10))
                            .foregroundStyle(gradient(tint.colors(isDark: colorScheme == .dark)))
                    }
                }
        } else if let custom = color.custom {
            // A theme's colours sit on its own background, as in its picture above.
            Circle().fill(Color(nsColor: custom.palette.panel.nsColor))
                .overlay { Circle().fill(gradient(custom.menuBarTint.dark)).padding(3.5) }
                .overlay { Circle().strokeBorder(Theme.edge) }
        } else if let accent = color.accent {
            Circle().fill(Theme.swatch(of: accent))
        }
    }

    private func gradient(_ colors: [ThemeColor]) -> LinearGradient {
        LinearGradient(colors: colors.map { Color(nsColor: $0.nsColor) }, startPoint: .leading, endPoint: .trailing)
    }
}

/// The icon as the menu bar shows it, at the end of a light and of a dark one, since the
/// menu bar can be either.
private struct MenuBarPicture: View {
    let icon: MenuBarIcon
    let tint: MenuBarTint?

    var body: some View {
        HStack(spacing: 0) {
            menuBar(isDark: false)
            menuBar(isDark: true)
        }
        .clipShape(.rect(cornerRadius: Theme.radius(7)))
        .overlay { RoundedRectangle(cornerRadius: Theme.radius(7)).strokeBorder(Theme.edge) }
        .accessibilityHidden(true)
    }

    private func menuBar(isDark: Bool) -> some View {
        let colors = tint?.colors(isDark: isDark) ?? []
        return HStack(spacing: 13) {
            Spacer(minLength: 0)
            if let image = icon.image(accessibilityDescription: icon.label, colors: colors) {
                Image(nsImage: image).renderingMode(colors.isEmpty ? .template : .original)
            }
            Group {
                Image(systemName: "wifi")
                Image(systemName: "battery.75percent")
                Image(systemName: "switch.2")
            }
            .font(.system(size: 13))
            .opacity(0.45)
        }
        .foregroundStyle(isDark ? Color.white : Color.black)
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity)
        .frame(height: 32)
        .background(isDark ? Color(white: 0.12) : Color(white: 0.93))
    }
}

/// The menu bar icons, laid out like a segmented control. Each one is the
/// same template image the menu bar shows, so the picker previews it exactly.
private struct MenuBarIconPicker: View {
    @Binding var selection: MenuBarIcon

    var body: some View {
        HStack(spacing: 2) {
            ForEach(MenuBarIcon.allCases, id: \.self) { icon in
                let isSelected = icon == selection
                Button { selection = icon } label: {
                    MenuBarIconImage(icon: icon)
                        .foregroundStyle(isSelected ? Theme.segOnFg : Theme.fg)
                        .frame(width: 32, height: 22)
                        .background {
                            if isSelected {
                                RoundedRectangle(cornerRadius: Theme.radius(5)).fill(Theme.segOn)
                                    .shadow(color: .black.opacity(Theme.isFlat ? 0 : 0.18), radius: 1, y: 1)
                            }
                        }
                        .contentShape(.rect(cornerRadius: Theme.radius(5)))
                }
                .buttonStyle(.plain)
                .help(icon.label)
                .accessibilityLabel(icon.label)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(2)
        .background(Theme.field, in: .rect(cornerRadius: Theme.radius(7)))
        .overlay { RoundedRectangle(cornerRadius: Theme.radius(7)).strokeBorder(Theme.fieldEdge) }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Menu bar icon")
    }
}

private struct MenuBarIconImage: View {
    let icon: MenuBarIcon

    var body: some View {
        if let image = icon.image(accessibilityDescription: icon.label) {
            Image(nsImage: image).renderingMode(.template)
        }
    }
}
