import AuthBarCore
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
            section("Appearance", note: "System follows your Mac. Matrix, Amber Terminal and Synthwave are always dark and keep their own colours.") {
                VStack(spacing: 0) {
                    // Three to a row: the standard themes, then the custom ones.
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10, alignment: .top), count: 3),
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
                    ThemeDivider()
                    FormRow(label: "Accounts") {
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
                    ThemeDivider()
                    FormRow(label: "Menu bar icon") {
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
            // Typed here, not at the call: the compiler lists only the first branch
            // for translation when a choice like this is passed as an optional argument.
            let securityWarning: LocalizedStringResource = model.keepOpenUntil == nil
                ? "Risky. While AuthBar is kept open, anyone who can use this Mac can read your codes, even after it sleeps. Only turn it on somewhere you trust."
                : "Risky. Anyone who can use this Mac can read your codes until the timer ends. Lock now if you step away."
            let securityNote: LocalizedStringResource = model.keepOpenUntil == nil
                ? "AuthBar also locks right away when your Mac sleeps, the screen locks or you switch users."
                : "AuthBar stays open through sleep and screen lock until then. It still locks when you switch users or quit."
            section("Security", warning: securityWarning, note: securityNote) {
                SecurityGroup()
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

    private func section(_ title: LocalizedStringResource, warning: LocalizedStringResource? = nil,
                         note: LocalizedStringResource? = nil,
                         @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            SectionLabel(title).padding(.horizontal, 4)
            content()
                .frame(maxWidth: .infinity, alignment: .leading)
                .themeGroup()
            if let warning {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Image(systemName: "exclamationmark.triangle")
                        .font(Theme.font(11, weight: .medium))
                        .accessibilityHidden(true)
                    Text(warning)
                        .font(Theme.font(11.5))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(Theme.warn)
                .padding(.horizontal, 4)
            }
            if let note { Text(note).themeNote().padding(.horizontal, 4) }
        }
    }

    /// "30 sec", "2 min" in the user's language: short enough for the choices to sit on the row.
    fileprivate static func short(_ seconds: Int) -> String {
        Duration.seconds(seconds).formatted(.units(allowed: [.minutes, .seconds], width: .abbreviated))
    }

    /// "14:32", or "2:32 PM" where the Mac uses the 12-hour clock.
    fileprivate static func time(_ date: Date) -> String {
        date.formatted(date: .omitted, time: .shortened)
    }

    static var version: String {
        let info = Bundle.main.infoDictionary
        return info?["CFBundleShortVersionString"] as? String ?? "?"
    }
}

/// The Security group: the lock timeout, then "keep open for 24 hours" as a row,
/// its inline confirmation, or its countdown while it runs.
private struct SecurityGroup: View {
    @Environment(AppModel.self) private var model
    @State private var isConfirming = false
    @State private var isStarting = false

    var body: some View {
        @Bindable var settings = model.settings
        VStack(spacing: 0) {
            FormRow(label: "Lock after") {
                if model.keepOpenUntil != nil {
                    Text("Paused · back to \(SettingsView.short(settings.lockTimeout)) after",
                         comment: "Beside “Lock after” while AuthBar is kept open for 24 hours. The placeholder is the usual timeout, such as “2 min”.")
                        .font(Theme.font(12))
                        .foregroundStyle(Theme.fg2)
                } else {
                    SegmentedControl(selection: $settings.lockTimeout,
                                     options: AppSettings.lockTimeoutChoices.map { ($0, SettingsView.short($0)) },
                                     compact: true)
                        .accessibilityLabel("Lock after")
                }
            }
            ThemeDivider()
            if let deadline = model.keepOpenUntil {
                KeepOpenCountdown(deadline: deadline, lock: model.lock)
            } else if isConfirming {
                confirmation
            } else {
                FormRow(label: "Keep open for 24 hours") {
                    Button("Turn on…") { isConfirming = true }
                        .buttonStyle(.themeRow)
                        .accessibilityLabel("Keep open for 24 hours")
                }
            }
        }
    }

    private var confirmation: some View {
        VStack(alignment: .trailing, spacing: 10) {
            VStack(alignment: .leading, spacing: 5) {
                // A window that starts now always ends tomorrow.
                Text("Keep AuthBar open until tomorrow at \(SettingsView.time(.now.addingTimeInterval(KeepOpen.duration)))?")
                    .font(Theme.font(13, weight: .semibold))
                    .foregroundStyle(Theme.warn)
                Text("Your codes stay visible without Touch ID for the next 24 hours, even after your Mac sleeps or the screen locks. Anyone who can use this Mac can read them.")
                    .font(Theme.font(12))
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(Theme.warnSoft, in: .rect(cornerRadius: Theme.radius(8)))
            HStack(spacing: 8) {
                Button("Cancel") { isConfirming = false }
                    .buttonStyle(.theme)
                    .keyboardShortcut(.cancelAction)
                Button("Keep open for 24h", action: start)
                    .buttonStyle(.themeCaution)
            }
            .disabled(isStarting)
        }
        .padding(12)
    }

    /// Asks for Touch ID first; the confirmation stays up if that is cancelled.
    private func start() {
        isStarting = true
        Task {
            let started = await model.startKeepOpen()
            isStarting = false
            if started { isConfirming = false }
        }
    }
}

/// Hours, minutes and seconds left, each on its own tile, ticking once a second
/// while the Settings window is on screen.
private struct KeepOpenCountdown: View {
    let deadline: Date
    let lock: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        // Starting the schedule at the window's start keeps ticks on its whole seconds.
        TimelineView(.periodic(from: deadline.addingTimeInterval(-KeepOpen.duration), by: 1)) { timeline in
            let left = KeepOpen.remaining(until: deadline, now: timeline.date)
            VStack(alignment: .leading, spacing: 12) {
                Text("Open without Touch ID for")
                    .font(Theme.font(12, weight: .semibold))
                    .foregroundStyle(Theme.warn)
                HStack(spacing: 8) {
                    tile(left.hours, LocalizedStringResource("hours", comment: "Caption under the hours of a countdown, whatever the number."))
                    tile(left.minutes, LocalizedStringResource("minutes", comment: "Caption under the minutes of a countdown, whatever the number."))
                    tile(left.seconds, LocalizedStringResource("seconds", comment: "Caption under the seconds of a countdown, whatever the number."))
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("\(Self.spoken(left)) left",
                                         comment: "VoiceOver: the time left, such as “23 hours, 59 minutes left”."))
                HStack {
                    // Whole sentences, so each language can place the day and the time itself.
                    Text(KeepOpen.endsToday(deadline, now: timeline.date)
                        ? "Locks today at \(SettingsView.time(deadline))"
                        : "Locks tomorrow at \(SettingsView.time(deadline))")
                        .font(Theme.font(12))
                        .foregroundStyle(Theme.fg2)
                    Spacer()
                    Button("Lock now", action: lock).buttonStyle(.themeRow)
                }
            }
            .padding(12)
        }
    }

    /// "23 hours, 59 minutes", worded by the system for the user's language.
    private static func spoken(_ left: KeepOpen.Remaining) -> String {
        Duration.seconds(left.hours * 3600 + left.minutes * 60)
            .formatted(.units(allowed: [.hours, .minutes], width: .wide))
    }

    private func tile(_ value: Int, _ unit: LocalizedStringResource) -> some View {
        VStack(spacing: 2) {
            Text(String(format: "%02d", value))
                .font(Theme.mono(36))
                .contentTransition(.numericText(countsDown: true))
                .animation(reduceMotion ? nil : .snappy(duration: 0.45), value: value)
            Text(unit)
                .font(Theme.font(11))
                .foregroundStyle(Theme.fg2)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(Theme.field, in: .rect(cornerRadius: Theme.radius(10)))
        .overlay { RoundedRectangle(cornerRadius: Theme.radius(10)).strokeBorder(Theme.line) }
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
