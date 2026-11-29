import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var settings = model.settings
        Form {
            Section {
                Toggle("Launch at login", isOn: Binding(
                    get: { settings.launchAtLogin }, set: { settings.setLaunchAtLogin($0) }))
                if let error = settings.launchAtLoginError {
                    Text(error).font(.caption).foregroundStyle(.secondary)
                }
            }
            Section {
                Picker("Lock after", selection: $settings.lockTimeout) {
                    ForEach(AppSettings.lockTimeoutChoices, id: \.seconds) { choice in
                        Text(choice.label).tag(choice.seconds)
                    }
                }
                Text("AuthBar also locks right away when your Mac sleeps, the screen locks, or you switch users.")
                    .font(.caption).foregroundStyle(.secondary)
            } header: {
                Text("Security")
            }
            Section {
                LabeledContent("Version", value: Self.version)
                Text("Secrets stay in this Mac’s Keychain. AuthBar never syncs, exports, or connects to the network.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 380)
        .fixedSize(horizontal: false, vertical: true)
        .onAppear { settings.refreshLaunchAtLogin() }
    }

    static var version: String {
        let info = Bundle.main.infoDictionary
        return "\(info?["CFBundleShortVersionString"] as? String ?? "?") (\(info?["CFBundleVersion"] as? String ?? "?"))"
    }
}
