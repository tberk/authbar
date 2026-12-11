import SwiftUI

/// Where to read more about AuthBar. Opened in the browser: AuthBar itself stays offline.
enum AppLinks {
    static let website = URL(string: "https://authbar.tberk.com")!
    static let sourceCode = URL(string: "https://github.com/tberk/authbar")!
}

/// The About pane: what AuthBar is, its version, where to find it on the web,
/// and what it does with secrets.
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
                    Text(verbatim: "AuthBar").font(Theme.font(17, weight: .semibold))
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
                }
            }
            .padding(.horizontal, 40)
            .frame(maxWidth: .infinity)
            SettingsSection {
                VStack(spacing: 0) {
                    HStack {
                        Text("Version").font(Theme.font(13))
                        Spacer()
                        Text(Self.version).font(Theme.font(13).monospacedDigit()).foregroundStyle(Theme.fg2)
                    }
                    .padding(.horizontal, 12)
                    .frame(height: 40)
                    .accessibilityElement(children: .combine)
                    ThemeDivider()
                    LinkRow(label: "Website", url: AppLinks.website)
                    ThemeDivider()
                    LinkRow(label: "Source code", url: AppLinks.sourceCode)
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
        .frame(height: 40)
    }

    /// The address without its scheme: "github.com/tberk/authbar".
    static func address(of url: URL) -> String {
        (url.host() ?? "") + url.path()
    }
}
