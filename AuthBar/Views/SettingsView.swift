import SwiftUI

@MainActor
struct SettingsActions {
    var exportAccounts: () -> Void
    var importBackup: () -> Void

    static let none = SettingsActions(exportAccounts: {}, importBackup: {})
}

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    var actions = SettingsActions.none

    var body: some View {
        @Bindable var settings = model.settings
        VStack(alignment: .leading, spacing: 18) {
            section("General") {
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
            section("Appearance", note: "System follows your Mac. Matrix is always dark and keeps its green accent.") {
                VStack(spacing: 0) {
                    HStack(alignment: .top, spacing: 10) {
                        ForEach(AppTheme.allCases, id: \.self) { theme in
                            ThemeThumbnail(theme: theme, isSelected: settings.theme == theme) { settings.theme = theme }
                                .frame(maxWidth: .infinity)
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
                        .disabled(Theme.isMatrix)
                        .opacity(Theme.isMatrix ? 0.35 : 1)
                        .accessibilityElement(children: .contain)
                        .accessibilityLabel("Accent colour")
                    }
                    ThemeDivider()
                    FormRow(label: "Account list") {
                        SegmentedControl(selection: $settings.density,
                                         options: AppDensity.allCases.map { ($0, $0.label) }, compact: true)
                            .accessibilityLabel("Account list density")
                    }
                    ThemeDivider()
                    FormRow(label: "Menu bar icon") {
                        MenuBarIconPicker(selection: $settings.menuBarIcon)
                    }
                }
            }
            section("Security", note: "AuthBar also locks right away when your Mac sleeps, the screen locks or you switch users.") {
                FormRow(label: "Lock after") {
                    SegmentedControl(selection: $settings.lockTimeout,
                                     options: AppSettings.lockTimeoutChoices.map { ($0.seconds, Self.short($0.seconds)) },
                                     compact: true)
                        .accessibilityLabel("Lock after")
                }
            }
            section("Backup", note: "Accounts stay on this Mac and don’t move with Time Machine or Migration Assistant.") {
                VStack(spacing: 0) {
                    FormRow(label: "Export accounts", note: "Encrypted file, or QR codes for your phone.") {
                        Button("Export…", action: actions.exportAccounts)
                            .buttonStyle(.themeRow)
                            .accessibilityLabel("Export accounts")
                    }
                    ThemeDivider()
                    FormRow(label: "Import backup", note: "Restore from an .authbar file.") {
                        Button("Import…", action: actions.importBackup)
                            .buttonStyle(.themeRow)
                            .accessibilityLabel("Import backup")
                    }
                }
            }
            section("About") {
                VStack(spacing: 0) {
                    HStack {
                        Text("Version").font(Theme.font(13))
                        Spacer()
                        Text(Self.version).font(Theme.font(13).monospacedDigit()).foregroundStyle(Theme.fg2)
                    }
                    .padding(.horizontal, 12)
                    .frame(height: 40)
                    ThemeDivider()
                    HStack(alignment: .firstTextBaseline, spacing: 9) {
                        Image(systemName: "checkmark.shield")
                            .font(Theme.font(13, weight: .medium))
                            .foregroundStyle(Theme.ok)
                            .accessibilityHidden(true)
                        Text("Secrets stay in this Mac’s Keychain. AuthBar never syncs or connects to the network, and only exports when you ask, with Touch ID.")
                            .themeNote()
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 20)
        .frame(width: 480)
        .fixedSize(horizontal: false, vertical: true)
        .background(Theme.window)
        .foregroundStyle(Theme.fg)
        .tint(Theme.accent)
        .onAppear { settings.refreshLaunchAtLogin() }
    }

    private func section(_ title: String, note: String? = nil, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            SectionLabel(title).padding(.horizontal, 4)
            content()
                .frame(maxWidth: .infinity, alignment: .leading)
                .themeGroup()
            if let note { Text(note).themeNote().padding(.horizontal, 4) }
        }
    }

    /// "30 s", "2 min": short enough for the choices to sit on the row.
    private static func short(_ seconds: Int) -> String {
        seconds < 60 ? "\(seconds) s" : "\(seconds / 60) min"
    }

    static var version: String {
        let info = Bundle.main.infoDictionary
        return info?["CFBundleShortVersionString"] as? String ?? "?"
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

/// The menu bar symbols, laid out like a segmented control.
private struct MenuBarIconPicker: View {
    @Binding var selection: MenuBarIcon

    var body: some View {
        HStack(spacing: 2) {
            ForEach(MenuBarIcon.allCases, id: \.self) { icon in
                let isSelected = icon == selection
                Button { selection = icon } label: {
                    Image(systemName: icon.symbolName)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(isSelected ? Theme.segOnFg : Theme.fg)
                        .frame(width: 32, height: 22)
                        .background {
                            if isSelected {
                                RoundedRectangle(cornerRadius: Theme.radius(5)).fill(Theme.segOn)
                                    .shadow(color: .black.opacity(Theme.isMatrix ? 0 : 0.18), radius: 1, y: 1)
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
