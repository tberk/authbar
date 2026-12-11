import SwiftUI

/// The Backup pane: export to a file or a phone, and restore from a file.
struct BackupSettings: View {
    let actions: SettingsActions

    var body: some View {
        SettingsSection(note: "Accounts stay on this Mac and don’t move with Time Machine or Migration Assistant.") {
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
    }
}
