import SwiftUI

/// The Backup pane: export to a file or a phone, and restore from a file.
struct BackupSettings: View {
    let actions: SettingsActions

    var body: some View {
        SettingsSection(note: "Accounts stay on this Mac and don’t move with Time Machine or Migration Assistant.") {
            VStack(spacing: 0) {
                row("square.and.arrow.up", label: "Export accounts", note: "Encrypted file, or QR codes for your phone.") {
                    Button("Export…", action: actions.exportAccounts)
                        .buttonStyle(.themeRow)
                        .accessibilityLabel("Export accounts")
                }
                ThemeDivider()
                row("square.and.arrow.down", label: "Import backup", note: "Restore from an .authbar file.") {
                    Button("Import…", action: actions.importBackup)
                        .buttonStyle(.themeRow)
                        .accessibilityLabel("Import backup")
                }
            }
        }
    }

    /// A form row with a symbol in front.
    private func row(_ symbol: String, label: LocalizedStringResource, note: LocalizedStringResource,
                     @ViewBuilder control: @escaping () -> some View) -> some View {
        HStack(spacing: 0) {
            Image(systemName: symbol)
                .font(Theme.font(15))
                .foregroundStyle(Theme.accentStyle)
                .frame(width: 32, height: 32)
                .background(Theme.field, in: .rect(cornerRadius: Theme.radius(8)))
                .overlay { RoundedRectangle(cornerRadius: Theme.radius(8)).strokeBorder(Theme.fieldEdge) }
                .padding(.leading, 12)
                .accessibilityHidden(true)
            FormRow(label: label, note: note, control: control)
        }
        .padding(.vertical, 3)
    }
}
