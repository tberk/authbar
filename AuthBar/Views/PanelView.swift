import AuthBarCore
import SwiftUI

struct PanelActions {
    var addAccount: (AddAccountMode) -> Void
    var openSettings: () -> Void
    var exportAccounts: () -> Void
    var startKeepOpen: () -> Void
    var extendKeepOpen: () -> Void
    var lock: () -> Void
    var unlock: () -> Void
    var quit: () -> Void
    var close: () -> Void
}

struct PanelView: View {
    static let size = CGSize(width: 340, height: 520)

    @Environment(AppModel.self) private var model
    let actions: PanelActions
    @FocusState private var searchFocused: Bool
    /// The first-use warning for "keep open" is waiting in the bottom bar.
    @State private var isConfirmingKeepOpen = false

    var body: some View {
        @Bindable var model = model
        VStack(spacing: 0) {
            header
            ThemeDivider()
            Group {
                if model.isUnlocked {
                    content
                } else {
                    LockedView(unlock: actions.unlock)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            ThemeDivider()
            footer
        }
        .id(Theme.identity)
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
                if let prompt = Theme.searchPrompt {
                    // A shell prompt stands in for the magnifier.
                    Text(prompt).font(Theme.mono(13, weight: .bold)).foregroundStyle(Theme.accentText).themeGlow()
                        .accessibilityHidden(true)
                } else {
                    Image(systemName: "magnifyingglass")
                        .font(Theme.font(13, weight: .medium))
                        .foregroundStyle(Theme.fg2)
                }
                TextField("Search accounts", text: $model.searchText,
                          prompt: Text("Search accounts").foregroundStyle(Theme.fg2))
                    .textFieldStyle(.plain)
                    .font(Theme.font(13))
                    .focused($searchFocused)
                    .disabled(!model.isUnlocked)
                    .onSubmit(copyFirstMatch)
                    .onKeyPress(.escape) {
                        if isConfirmingKeepOpen { isConfirmingKeepOpen = false } else { actions.close() }
                        return .handled
                    }
            }
            .padding(.horizontal, 9)
            .frame(height: 32)
            .background(Theme.field, in: .rect(cornerRadius: Theme.radius(8)))
            .overlay {
                if model.isSearching {
                    // A hairline in the accent colour with the soft focus halo around it.
                    RoundedRectangle(cornerRadius: Theme.radius(8) + 3).strokeBorder(Theme.focus, lineWidth: 3)
                        .padding(-3)
                    RoundedRectangle(cornerRadius: Theme.radius(8)).strokeBorder(Theme.accentText)
                } else {
                    RoundedRectangle(cornerRadius: Theme.radius(8)).strokeBorder(Theme.fieldEdge)
                }
            }
            .opacity(model.isUnlocked ? 1 : 0.55)
            .padding(.trailing, 4)

            if model.isUnlocked {
                Menu {
                    Button("Import from Google Authenticator…") { actions.addAccount(.googleImport) }
                    Button("Scan Setup QR Code…") { actions.addAccount(.scanQR) }
                    Button("Enter Setup Key…") { actions.addAccount(.manual) }
                    Divider()
                    Button("Restore AuthBar Backup…") { actions.addAccount(.backup) }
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
                Button("Export Accounts…", action: actions.exportAccounts)
                    .disabled(!model.isUnlocked || model.accounts.isEmpty)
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
        .padding(.top, 10)
        .padding(.bottom, 8)
    }

    // MARK: Content

    @ViewBuilder
    private var content: some View {
        let visible = model.visibleAccounts
        VStack(spacing: 0) {
            if model.accountLoadState != .complete {
                AccountLoadWarning()
            }
            if !model.accounts.isEmpty || model.accountLoadState == .complete {
                accountContent(visible)
            }
        }
    }

    @ViewBuilder
    private func accountContent(_ visible: [Account]) -> some View {
        if model.accounts.isEmpty {
            EmptyStateView(addAccount: actions.addAccount)
        } else if visible.isEmpty {
            NoMatchesView(query: model.searchText)
        } else {
            AccountListView(accounts: visible, onCopied: actions.close)
                .id(model.keepOpenUntil) // Restart code loads when setup replaces the session.
                .disabled(model.isEditingAccounts)
                // Kept faint so the rows stay easy to read.
                .background { ThemeBackdrop(intensity: 0.3, paused: !model.isPanelVisible) }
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
                KeepOpenBar(actions: actions, isConfirming: $isConfirmingKeepOpen)
            }
        }
        .modifier(PanelFooter())
    }

    private func copyFirstMatch() {
        // Return must not copy a code while a question is on screen.
        guard !isConfirmingKeepOpen, let first = model.visibleAccounts.first, !model.isEditingAccounts else { return }
        model.copyCode(for: first, onCopied: actions.close)
    }
}

/// The strip along the bottom of the panel.
struct PanelFooter: ViewModifier {
    static let inset: CGFloat = 12

    func body(content: Content) -> some View {
        content
            .font(Theme.font(Theme.isMonospaced ? 11 : 11.5)) // monospaced runs wide, so it drops a full point
            .foregroundStyle(Theme.fg2)
            .lineLimit(1)
            .minimumScaleFactor(0.8) // a long translation shrinks a little before it is cut short
            .padding(.horizontal, Self.inset)
            .frame(height: 54) // the same in every state, so the list above never moves
    }
}

struct AccountLoadWarning: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(spacing: 10) {
            NoticeText("AuthBar couldn’t read all accounts from the Keychain.")
            Spacer(minLength: 0)
            Button("Retry") { Task { await model.reloadAccounts() } }.buttonStyle(.themeRow)
        }
        .padding(10)
        .background(Theme.warnSoft)
    }
}

private struct LockedView: View {
    @Environment(AppModel.self) private var model
    let unlock: () -> Void

    /// A busy backdrop would show through the prompt, so it gets a box of its own.
    private var isBoxed: Bool { Theme.backdrop?.boxesLockPrompt ?? false }

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "lock")
                .font(Theme.font(23, weight: .medium))
                .foregroundStyle(Theme.accentStyle)
                .themeGlow()
                .frame(width: 56, height: 56)
                .background(Theme.surface, in: .rect(cornerRadius: Theme.radius(14)))
                .overlay { RoundedRectangle(cornerRadius: Theme.radius(14)).strokeBorder(Theme.edge) }
                .accessibilityHidden(true)
            VStack(spacing: 5) {
                Text("AuthBar is locked").font(Theme.font(15, weight: .semibold))
                Text("Use Touch ID or your Mac password to see your codes.")
                    .font(Theme.font(12.5))
                    .foregroundStyle(Theme.fg2)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button(action: unlock) {
                HStack(spacing: 7) {
                    Text("Unlock")
                    Text(verbatim: "↵")
                        .font(Theme.font(11, weight: .medium))
                        .frame(width: 18, height: 16)
                        .overlay { RoundedRectangle(cornerRadius: Theme.radius(4)).strokeBorder(Theme.onAccent2) }
                        .accessibilityHidden(true)
                }
            }
            .buttonStyle(ThemeButtonStyle(prominent: true, height: 30))
            .keyboardShortcut(.defaultAction)
            .disabled(model.lockState == .unlocking)
        }
        .padding(.horizontal, isBoxed ? 20 : 36)
        .padding(.vertical, isBoxed ? 22 : 0)
        .background {
            if isBoxed {
                RoundedRectangle(cornerRadius: Theme.radius(10)).fill(Theme.panel)
                    .overlay { RoundedRectangle(cornerRadius: Theme.radius(10)).strokeBorder(Theme.edge) }
            }
        }
        .padding(.horizontal, isBoxed ? 28 : 0)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { ThemeBackdrop(paused: !model.isPanelVisible) }
    }
}

struct NoMatchesView: View {
    let query: String

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(Theme.font(22, weight: .medium))
                .foregroundStyle(Theme.fg2)
                .padding(.bottom, 6)
                .accessibilityHidden(true)
            Text("No matches").font(Theme.font(14, weight: .semibold))
            Text("Nothing matches “\(query.trimmingCharacters(in: .whitespaces))”.")
                .font(Theme.font(12.5))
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
                Text("No accounts yet").font(Theme.font(15, weight: .semibold))
                Text("Move your accounts over from Google Authenticator, or add one by QR code or setup key.")
                    .font(Theme.font(12.5))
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
                ActionRow(icon: "doc.badge.arrow.up", title: "Restore an AuthBar backup",
                          subtitle: "Open a .authbar file you exported") {
                    addAccount(.backup)
                }
            }
        }
        .padding(.horizontal, 20)
    }
}

private struct ActionRow: View {
    let icon: String
    let title: LocalizedStringResource
    let subtitle: LocalizedStringResource
    var prominent = false
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(Theme.font(15, weight: .medium))
                    .frame(width: 20)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(Theme.font(13, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.85)
                    Text(subtitle)
                        .font(Theme.font(11.5))
                        .foregroundStyle(prominent ? Theme.onAccent2 : Theme.fg2)
                        .lineLimit(Theme.isMonospaced ? 2 : 1) // monospaced subtitles wrap
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
            }
            .foregroundStyle(prominent ? Theme.onAccent : Theme.fg)
            .padding(.horizontal, 12)
            .frame(height: Theme.isMonospaced ? 64 : 56)
            .background(prominent ? Theme.accent : Theme.surface, in: .rect(cornerRadius: Theme.radius(10)))
            .overlay {
                if !prominent { RoundedRectangle(cornerRadius: Theme.radius(10)).strokeBorder(Theme.line) }
            }
            .opacity(isHovered ? 0.88 : 1)
            .contentShape(.rect(cornerRadius: Theme.radius(10)))
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}
