import SwiftUI

/// The General pane: starting with the Mac, how the panel lists accounts, and
/// the icon in the menu bar.
struct GeneralSettings: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var settings = model.settings
        VStack(alignment: .leading, spacing: 18) {
            SettingsSection {
                VStack(alignment: .leading, spacing: 6) {
                    Toggle(isOn: Binding(get: { settings.launchAtLogin }, set: { settings.setLaunchAtLogin($0) })) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Launch at login").font(Theme.font(13))
                            Text("Keep AuthBar in the menu bar after you restart.").themeNote()
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .toggleStyle(ThemeSwitchStyle())
                    if let error = settings.launchAtLoginError {
                        Text(error).themeNote().foregroundStyle(Theme.warn)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .frame(minHeight: 52)
            }
            SettingsSection(LocalizedStringResource("Accounts", comment: "Heading of the accounts that aren’t pinned, and the Settings heading over how the panel lists them.")) {
                VStack(spacing: 0) {
                    FormRow(label: LocalizedStringResource("Layout", comment: "Settings row: show the accounts as tiles or as a list.")) {
                        SegmentedControl(selection: $settings.layout,
                                         options: AppLayout.allCases.map { ($0, $0.label) }, compact: true)
                            .accessibilityLabel("Account layout")
                    }
                    ThemeDivider()
                    // Density sizes the rows; tiles have a single size.
                    FormRow(label: "List rows") {
                        SegmentedControl(selection: $settings.density,
                                         options: AppDensity.allCases.map { ($0, $0.label) }, compact: true)
                            .disabled(settings.layout != .list)
                            .opacity(settings.layout == .list ? 1 : 0.35)
                            .accessibilityLabel("List row density")
                    }
                }
            }
            SettingsSection(LocalizedStringResource("Menu bar", comment: "Settings heading: AuthBar’s icon in the menu bar.")) {
                VStack(spacing: 0) {
                    FormRow(label: LocalizedStringResource("Icon", comment: "Settings row: which icon AuthBar shows in the menu bar.")) {
                        MenuBarIconPicker(selection: $settings.menuBarIcon)
                    }
                    ThemeDivider()
                    Toggle(isOn: $settings.menuBarIconUsesColor) {
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 1) {
                                Text("Colour icon").font(Theme.font(13))
                                Text("Paint the icon in the theme’s colours. Light and Dark use your accent colour.")
                                    .themeNote()
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            MenuBarIconPreview(icon: settings.menuBarIcon,
                                               tint: settings.effectiveMenuBarTint)
                        }
                    }
                    .toggleStyle(ThemeSwitchStyle())
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .frame(minHeight: 52)
                }
            }
        }
        .onAppear { settings.refreshLaunchAtLogin() }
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

/// The icon as the menu bar shows it right now, on a light and a dark strip,
/// since the menu bar can be either.
private struct MenuBarIconPreview: View {
    let icon: MenuBarIcon
    let tint: MenuBarTint?

    var body: some View {
        HStack(spacing: 0) {
            strip(isDark: false)
            strip(isDark: true)
        }
        .clipShape(.rect(cornerRadius: Theme.radius(5)))
        .overlay { RoundedRectangle(cornerRadius: Theme.radius(5)).strokeBorder(Theme.fieldEdge) }
        .accessibilityHidden(true)
    }

    private func strip(isDark: Bool) -> some View {
        let colors = tint?.colors(isDark: isDark) ?? []
        return Group {
            if let image = icon.image(accessibilityDescription: icon.label, colors: colors) {
                Image(nsImage: image).renderingMode(colors.isEmpty ? .template : .original)
            }
        }
        .foregroundStyle(isDark ? Color.white : Color.black)
        .frame(width: 30, height: 22)
        .background(isDark ? Color(white: 0.12) : Color(white: 0.93))
    }
}
