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
    @Environment(AppModel.self) private var model
    let actions: PanelActions
    @FocusState private var searchFocused: Bool

    var body: some View {
        @Bindable var model = model
        VStack(spacing: 0) {
            header
            Divider()
            if model.isUnlocked {
                content
            } else {
                LockedView()
            }
        }
        .frame(width: 320, height: 420)
        .onChange(of: model.panelOpenCount, initial: true) { searchFocused = true }
        .alert("Something went wrong", isPresented: Binding(
            get: { model.errorMessage != nil }, set: { if !$0 { model.errorMessage = nil } })) {
            Button("OK") {}
        } message: {
            Text(model.errorMessage ?? "")
        }
    }

    private var header: some View {
        @Bindable var model = model
        return HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField("Search", text: $model.searchText)
                .textFieldStyle(.plain)
                .focused($searchFocused)
                .disabled(!model.isUnlocked)
                .onSubmit(copyFirstMatch)
                .onKeyPress(.escape) { actions.close(); return .handled }
            Menu {
                Button("Import from Google Authenticator…") { actions.addAccount(.googleImport) }
                Button("Scan Setup QR Code…") { actions.addAccount(.scanQR) }
                Button("Enter Setup Key…") { actions.addAccount(.manual) }
            } label: {
                Image(systemName: "plus")
            }
            .menuStyle(.button)
            .buttonStyle(.borderless)
            .menuIndicator(.hidden)
            .fixedSize()
            .help("Add account")
            Menu {
                Button("Settings…", action: actions.openSettings)
                Button("Lock Now", action: actions.lock).disabled(!model.isUnlocked)
                Divider()
                Button("Quit AuthBar", action: actions.quit)
            } label: {
                Image(systemName: "gearshape")
            }
            .menuStyle(.button)
            .buttonStyle(.borderless)
            .menuIndicator(.hidden)
            .fixedSize()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }

    @ViewBuilder
    private var content: some View {
        let visible = model.visibleAccounts
        if model.accounts.isEmpty {
            EmptyStateView(addAccount: actions.addAccount)
        } else if visible.isEmpty {
            ContentUnavailableView.search(text: model.searchText)
        } else {
            AccountListView(accounts: visible, onCopied: copied)
        }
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
        VStack(spacing: 12) {
            Spacer()
            Image(systemName: "lock.fill").font(.system(size: 32)).foregroundStyle(.secondary)
            Text("AuthBar is locked").font(.headline)
            Button("Unlock") { Task { await model.unlock() } }
                .keyboardShortcut(.defaultAction)
                .disabled(model.lockState == .unlocking)
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }
}

private struct EmptyStateView: View {
    let addAccount: (AddAccountMode) -> Void

    var body: some View {
        VStack(spacing: 10) {
            Spacer()
            Image(systemName: "qrcode.viewfinder").font(.system(size: 34)).foregroundStyle(.secondary)
            Text("No accounts yet").font(.headline)
            Text("Move your accounts over from Google Authenticator, or add one by QR code or setup key.")
                .font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center)
            Button("Import from Google Authenticator…") { addAccount(.googleImport) }
                .buttonStyle(.borderedProminent)
            HStack {
                Button("Scan QR Code…") { addAccount(.scanQR) }
                Button("Enter Key…") { addAccount(.manual) }
            }
            Spacer()
        }
        .padding(20)
    }
}
