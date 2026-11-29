import AuthBarCore
import SwiftUI

struct PanelActions {
    var addAccount: (AddAccountMode) -> Void
    var openSettings: () -> Void
    var lock: () -> Void
    var quit: () -> Void
    var close: () -> Void
}

struct PanelView: View {
    static let size = CGSize(width: 340, height: 468)

    @Environment(AppModel.self) private var model
    let actions: PanelActions
    @FocusState private var searchFocused: Bool

    var body: some View {
        @Bindable var model = model
        VStack(spacing: 0) {
            header
            ThemeDivider()
            Group {
                if model.isUnlocked {
                    content
                } else {
                    LockedView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            ThemeDivider()
            footer
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .background(Theme.panel)
        .foregroundStyle(Theme.fg)
        .tint(Theme.accent)
        .onChange(of: model.panelOpenCount, initial: true) { searchFocused = true }
        .alert("Something went wrong", isPresented: Binding(
            get: { model.errorMessage != nil }, set: { if !$0 { model.errorMessage = nil } })) {
            Button("OK") {}
        } message: {
            Text(model.errorMessage ?? "")
        }
    }

    // MARK: Header

    private var header: some View {
        @Bindable var model = model
        return HStack(spacing: 4) {
            HStack(spacing: 7) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Theme.fg3)
                TextField("Search accounts", text: $model.searchText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13))
                    .focused($searchFocused)
                    .disabled(!model.isUnlocked)
                    .onSubmit(copyFirstMatch)
                    .onKeyPress(.escape) { actions.close(); return .handled }
            }
            .padding(.horizontal, 9)
            .frame(height: 32)
            .background(Theme.inset, in: .rect(cornerRadius: 9))
            .overlay {
                if model.isSearching { RoundedRectangle(cornerRadius: 9).strokeBorder(Theme.accent, lineWidth: 2) }
            }
            .opacity(model.isUnlocked ? 1 : 0.55)
            .padding(.trailing, 4)

            if model.isUnlocked {
                Menu {
                    Button("Import from Google Authenticator…") { actions.addAccount(.googleImport) }
                    Button("Scan Setup QR Code…") { actions.addAccount(.scanQR) }
                    Button("Enter Setup Key…") { actions.addAccount(.manual) }
                } label: {
                    Image(systemName: "plus").iconButtonChrome()
                }
                .menuStyle(.button)
                .buttonStyle(.plain)
                .menuIndicator(.hidden)
                .fixedSize()
                .help("Add account")
                .accessibilityLabel("Add account")
            }
            Menu {
                Button("Settings…", action: actions.openSettings)
                Button("Lock Now", action: actions.lock).disabled(!model.isUnlocked)
                Divider()
                Button("Quit AuthBar", action: actions.quit)
            } label: {
                Image(systemName: "ellipsis").iconButtonChrome()
            }
            .menuStyle(.button)
            .buttonStyle(.plain)
            .menuIndicator(.hidden)
            .fixedSize()
            .help("More")
            .accessibilityLabel("More")
        }
        .padding(.leading, 10)
        .padding(.trailing, 8)
        .padding(.vertical, 10)
    }

    // MARK: Content

    @ViewBuilder
    private var content: some View {
        let visible = model.visibleAccounts
        if model.accounts.isEmpty {
            EmptyStateView(addAccount: actions.addAccount)
        } else if visible.isEmpty {
            NoMatchesView(query: model.searchText)
        } else {
            AccountListView(accounts: visible, onCopied: copied)
        }
    }

    // MARK: Footer

    private var footer: some View {
        HStack(spacing: 8) {
            if !model.isUnlocked {
                Text("Locks again on sleep, screen lock or user switch").frame(maxWidth: .infinity)
            } else if model.accounts.isEmpty {
                Text("Secrets stay in this Mac’s Keychain").frame(maxWidth: .infinity)
            } else if model.copiedAccountID != nil {
                Text("Clears from the clipboard in 30 s")
                Spacer()
            } else if model.isSearching {
                if !model.visibleAccounts.isEmpty {
                    HStack(spacing: 6) { KeyCap("↵"); Text("Copy top match") }
                }
                Spacer()
                HStack(spacing: 6) { KeyCap("esc"); Text("Close") }
            } else {
                Button(action: actions.lock) {
                    Label("Lock now", systemImage: "lock")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(Theme.fg2)
                        .padding(.horizontal, 6)
                        .frame(height: 24)
                        .contentShape(.rect(cornerRadius: 6))
                }
                .buttonStyle(.plain)
                .padding(.leading, -6)
                Spacer()
                Text("Click a row to copy")
            }
        }
        .font(.system(size: 11.5))
        .foregroundStyle(Theme.fg3)
        .lineLimit(1)
        .padding(.horizontal, 12)
        .frame(height: 36)
    }

    private func copyFirstMatch() {
        guard let first = model.visibleAccounts.first, model.copyCode(for: first) else { return }
        copied()
    }

    private func copied() {
        Task {
            try? await Task.sleep(for: .milliseconds(450))
            actions.close()
        }
    }
}

private struct LockedView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: "lock")
                .font(.system(size: 26, weight: .medium))
                .foregroundStyle(Theme.accent)
                .frame(width: 64, height: 64)
                .background(Theme.accentSoft, in: .rect(cornerRadius: 20))
                .accessibilityHidden(true)
            VStack(spacing: 6) {
                Text("AuthBar is locked").font(.system(size: 16, weight: .semibold))
                Text("Use Touch ID or your Mac password to see your codes.")
                    .font(.system(size: 12.5))
                    .foregroundStyle(Theme.fg2)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button { Task { await model.unlock() } } label: {
                HStack(spacing: 7) {
                    Text("Unlock")
                    Text("↵")
                        .font(Theme.mono(10.5))
                        .frame(width: 18, height: 18)
                        .overlay { RoundedRectangle(cornerRadius: 5).strokeBorder(Theme.onAccent.opacity(0.7)) }
                        .accessibilityHidden(true)
                }
            }
            .buttonStyle(ThemeButtonStyle(prominent: true, height: 34))
            .keyboardShortcut(.defaultAction)
            .disabled(model.lockState == .unlocking)
        }
        .padding(.horizontal, 36)
    }
}

struct NoMatchesView: View {
    let query: String

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 22, weight: .medium))
                .foregroundStyle(Theme.fg3)
                .padding(.bottom, 6)
                .accessibilityHidden(true)
            Text("No matches").font(.system(size: 14, weight: .semibold))
            Text("Nothing matches “\(query.trimmingCharacters(in: .whitespaces))”.")
                .font(.system(size: 12.5))
                .foregroundStyle(Theme.fg2)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 36)
    }
}

struct EmptyStateView: View {
    let addAccount: (AddAccountMode) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 6) {
                Text("No accounts yet").font(.system(size: 16, weight: .semibold))
                Text("Move your accounts over from Google Authenticator, or add one by QR code or setup key.")
                    .font(.system(size: 12.5))
                    .foregroundStyle(Theme.fg2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 4)
            VStack(spacing: 8) {
                ActionRow(icon: "square.and.arrow.down", title: "Import from Google Authenticator",
                          subtitle: "Scan the export QR codes from your phone", prominent: true) {
                    addAccount(.googleImport)
                }
                ActionRow(icon: "qrcode.viewfinder", title: "Scan a setup QR code",
                          subtitle: "From a website’s two-factor settings") {
                    addAccount(.scanQR)
                }
                ActionRow(icon: "key", title: "Enter a setup key",
                          subtitle: "Type the Base32 key by hand") {
                    addAccount(.manual)
                }
            }
        }
        .padding(.horizontal, 20)
    }
}

private struct ActionRow: View {
    let icon: String
    let title: String
    let subtitle: String
    var prominent = false
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .medium))
                    .frame(width: 20)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(.system(size: 13, weight: .semibold))
                    Text(subtitle)
                        .font(.system(size: 11.5))
                        .foregroundStyle(prominent ? Theme.onAccent.opacity(0.85) : Theme.fg3)
                }
                .lineLimit(1)
                Spacer(minLength: 0)
            }
            .foregroundStyle(prominent ? Theme.onAccent : Theme.fg)
            .padding(.horizontal, 12)
            .frame(height: 56)
            .background(prominent ? Theme.accent : Theme.inset, in: .rect(cornerRadius: 10))
            .overlay {
                if !prominent { RoundedRectangle(cornerRadius: 10).strokeBorder(Theme.line) }
            }
            .opacity(isHovered ? 0.88 : 1)
            .contentShape(.rect(cornerRadius: 10))
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}
