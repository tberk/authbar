import SwiftUI

/// The General pane: starting with the Mac, how the panel lists accounts, and when AuthBar locks.
struct GeneralSettings: View {
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let settings = model.settings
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
                HStack(spacing: 10) {
                    choice(LocalizedStringResource("Tiles", comment: "Layout choice: accounts as a grid of squares."), .tiles)
                    choice(LocalizedStringResource("List", comment: "Layout choice: accounts as rows."), .list, .comfortable)
                    choice(LocalizedStringResource("Compact list", comment: "Layout choice: accounts as shorter rows."), .list, .compact)
                }
                .padding(12)
                .accessibilityElement(children: .contain)
                .accessibilityLabel("Account layout")
            }
            // Last, so nothing below it moves when its confirmation or countdown opens.
            SecuritySettings()
        }
        .onAppear { settings.refreshLaunchAtLogin() }
    }

    /// Density sizes the list's rows. Tiles have a single size, so picking them leaves it alone.
    private func choice(_ label: LocalizedStringResource, _ layout: AppLayout, _ density: AppDensity? = nil) -> some View {
        let settings = model.settings
        let isSelected = settings.layout == layout && (density == nil || settings.density == density)
        return PictureChoice(label: String(localized: label), isSelected: isSelected, height: 72) {
            settings.layout = layout
            if let density { settings.density = density }
        } picture: {
            MiniaturePanel(colors: Theme.miniature(of: Theme.choice, isDark: colorScheme == .dark),
                           layout: layout, density: density ?? .comfortable)
        }
    }
}
