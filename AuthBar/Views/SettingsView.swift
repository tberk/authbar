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
                VStack(alignment: .leading, spacing: 8) {
                    Toggle(isOn: Binding(get: { settings.launchAtLogin }, set: { settings.setLaunchAtLogin($0) })) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Launch at login").font(Theme.font(13, weight: .semibold))
                            Text("Keep AuthBar in the menu bar after you restart.").themeNote()
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .toggleStyle(ThemeSwitchStyle())
                    if let error = settings.launchAtLoginError {
                        Text(error).themeNote().foregroundStyle(Theme.warn)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
            }
            section("Appearance") {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Theme").font(Theme.font(13, weight: .semibold))
                    SegmentedControl(selection: $settings.theme,
                                     options: AppTheme.allCases.map { ($0, $0.label) }, tone: .accent)
                        .accessibilityLabel("Theme")
                    Text("System follows your Mac. Matrix is always dark.").themeNote()
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
            }
            section("Security") {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Lock after").font(Theme.font(13, weight: .semibold))
                    SegmentedControl(selection: $settings.lockTimeout,
                                     options: AppSettings.lockTimeoutChoices.map { ($0.seconds, $0.label) },
                                     tone: .accent)
                        .accessibilityLabel("Lock after")
                    Text("AuthBar also locks right away when your Mac sleeps, the screen locks, or you switch users.")
                        .themeNote()
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
            }
            section("Backup") {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        Button("Export Accounts…", action: actions.exportAccounts).buttonStyle(.theme)
                        Button("Import Backup…", action: actions.importBackup).buttonStyle(.theme)
                    }
                    Text("Accounts stay on this Mac and don’t move with Time Machine or Migration Assistant. Keep an encrypted backup, or move them to your phone with QR codes.")
                        .themeNote()
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
            }
            section("About") {
                VStack(spacing: 0) {
                    HStack {
                        Text("Version").font(Theme.font(13, weight: .semibold))
                        Spacer()
                        Text(Self.version).font(Theme.font(13).monospacedDigit()).foregroundStyle(Theme.fg2)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    ThemeDivider()
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Image(systemName: "checkmark.shield")
                            .font(Theme.font(13, weight: .medium))
                            .foregroundStyle(Theme.ok)
                            .accessibilityHidden(true)
                        Text("Secrets stay in this Mac’s Keychain. AuthBar never syncs or connects to the network, and only exports when you ask, with Touch ID.")
                            .themeNote()
                            .foregroundStyle(Theme.fg2)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 14)
        .padding(.bottom, 20)
        .frame(width: 420)
        .fixedSize(horizontal: false, vertical: true)
        .background(Theme.panel)
        .foregroundStyle(Theme.fg)
        .tint(Theme.accent)
        .onAppear { settings.refreshLaunchAtLogin() }
    }

    private func section(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(title).padding(.horizontal, 2)
            content()
                .frame(maxWidth: .infinity, alignment: .leading)
                .themeGroup()
        }
    }

    static var version: String {
        let info = Bundle.main.infoDictionary
        return info?["CFBundleShortVersionString"] as? String ?? "?"
    }
}
