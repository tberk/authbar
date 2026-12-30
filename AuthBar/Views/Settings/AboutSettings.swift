import SwiftUI

/// Where to read more about AuthBar. Opened in the browser: AuthBar itself stays offline.
enum AppLinks {
    static let website = URL(string: "https://authbar.tberk.com")!
    static let sourceCode = URL(string: "https://github.com/tberk/authbar")!
}

/// The About pane: what AuthBar is, its version, where to find it on the web,
/// what it does with secrets, and a way to quit.
struct AboutSettings: View {
    var body: some View {
        VStack(spacing: 16) {
            VStack(spacing: 8) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .frame(width: 72, height: 72)
                    .accessibilityHidden(true)
                VStack(spacing: 3) {
                    // The app's name is the same in every language.
                    Text(verbatim: "AuthBar").font(Theme.titleFont(17))
                    Text("Version \(Self.version)", comment: "About pane: under the app name. The placeholder is a number such as 1.4.0.")
                        .font(Theme.font(12.5).monospacedDigit())
                        .foregroundStyle(Theme.fg2)
                    if BuildInfo.isDevelopment {
                        Text("Development build", comment: "About pane: shown under the app name in local Debug builds.")
                            .font(Theme.font(11.5, weight: .semibold))
                            .foregroundStyle(Theme.warn)
                    }
                    Text("A two-factor authenticator for the macOS menu bar. Offline, open source, and free.")
                        .font(Theme.font(12.5))
                        .foregroundStyle(Theme.fg2)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 6)
                }
            }
            .padding(.horizontal, 40)
            .frame(maxWidth: .infinity)
            SettingsSection {
                VStack(spacing: 0) {
                    LinkRow(label: "Website", url: AppLinks.website)
                    ThemeDivider()
                    LinkRow(label: "Source code", url: AppLinks.sourceCode)
                }
            }
            SettingsSection {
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
            // Also in the menu bar icon's right-click menu, which is easy to miss.
            Button("Quit AuthBar") { NSApp.terminate(nil) }
                .buttonStyle(.themeRow)
            if let copyright = Bundle.main.infoDictionary?["NSHumanReadableCopyright"] as? String {
                Text(verbatim: copyright).themeNote()
            }
        }
    }

    static var version: String {
        let info = Bundle.main.infoDictionary
        return info?["CFBundleShortVersionString"] as? String ?? "?"
    }
}

/// A row that opens a web page in the browser, showing where it leads.
private struct LinkRow: View {
    let label: LocalizedStringResource
    let url: URL

    var body: some View {
        HStack {
            Text(label).font(Theme.font(13))
            Spacer()
            Link(destination: url) {
                HStack(spacing: 4) {
                    Text(verbatim: Self.address(of: url))
                    Image(systemName: "arrow.up.right")
                        .font(Theme.font(10, weight: .semibold))
                        .accessibilityHidden(true)
                }
                .font(Theme.font(13))
                .foregroundStyle(Theme.accentStyle)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(label))
            .accessibilityValue(Text(verbatim: Self.address(of: url)))
        }
        .padding(.horizontal, 12)
        .frame(height: 44)
    }

    /// The address without its scheme: "github.com/tberk/authbar".
    static func address(of url: URL) -> String {
        (url.host() ?? "") + url.path()
    }
}
