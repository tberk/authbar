import AuthBarCore
import SwiftUI

struct AccountListView: View {
    @Environment(AppModel.self) private var model
    let accounts: [Account]
    let onCopied: () -> Void

    @State private var renaming: Account?
    @State private var renameIssuer = ""
    @State private var renameName = ""
    @State private var deleting: Account?

    var body: some View {
        let pinned = accounts.filter(\.isPinned)
        let others = accounts.filter { !$0.isPinned }
        List {
            if !pinned.isEmpty {
                Section("Pinned") { rows(pinned, pinned: true) }
            }
            Section(pinned.isEmpty ? "" : "Accounts") { rows(others, pinned: false) }
        }
        .listStyle(.sidebar)
        .scrollContentBackground(.hidden)
        .alert("Rename Account", isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
            TextField("Issuer", text: $renameIssuer)
            TextField("Account name", text: $renameName)
            Button("Cancel", role: .cancel) {}
            Button("Rename") {
                if let renaming { model.rename(renaming, issuer: renameIssuer, name: renameName) }
            }
        }
        .alert("Delete \(deleting?.displayTitle ?? "account")?", isPresented: Binding(
            get: { deleting != nil }, set: { if !$0 { deleting = nil } })) {
            Button("Cancel", role: .cancel) {}
            Button("Delete", role: .destructive) {
                if let deleting { model.delete(deleting) }
            }
        } message: {
            Text("The secret is removed from this Mac permanently. Make sure you can still sign in to this account another way.")
        }
    }

    @ViewBuilder
    private func rows(_ list: [Account], pinned: Bool) -> some View {
        ForEach(list) { account in
            AccountRow(account: account, onCopied: onCopied)
                .contextMenu {
                    Button(account.isPinned ? "Unpin" : "Pin to Top") { model.togglePin(account) }
                    Button("Rename…") {
                        renameIssuer = account.issuer
                        renameName = account.name
                        renaming = account
                    }
                    Divider()
                    Button("Delete…", role: .destructive) { deleting = account }
                }
        }
        // Manual reordering only makes sense on the unfiltered list.
        .onMove(perform: model.isSearching ? nil : { model.move(pinned: pinned, from: $0, to: $1) })
    }
}

struct AccountRow: View {
    @Environment(AppModel.self) private var model
    let account: Account
    let onCopied: () -> Void
    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text(account.displayTitle).font(.body.weight(.medium)).lineLimit(1)
                if !account.displaySubtitle.isEmpty {
                    Text(account.displaySubtitle).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            Spacer(minLength: 4)
            if model.copiedAccountID == account.id {
                Label("Copied", systemImage: "checkmark").font(.caption.weight(.semibold))
                    .foregroundStyle(.green)
            } else if isHovered {
                // Only the hovered row computes a code and ticks once a second.
                CodeView(account: account)
            }
        }
        .padding(.vertical, 3)
        .contentShape(Rectangle())
        .onHover { isHovered = $0 }
        .onTapGesture {
            if model.copyCode(for: account) { onCopied() }
        }
        .help("Click to copy the code")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { if model.copyCode(for: account) { onCopied() } }
    }
}

struct CodeView: View {
    @Environment(AppModel.self) private var model
    let account: Account

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { timeline in
            let period = account.parameters.period
            let remaining = TOTP.secondsRemaining(at: timeline.date, period: period)
            HStack(spacing: 6) {
                Text(Self.format(model.code(for: account, at: timeline.date) ?? ""))
                    .font(.system(.body, design: .monospaced).weight(.semibold))
                    .foregroundStyle(remaining <= 5 ? .orange : .primary)
                CountdownRing(remaining: remaining, period: period)
            }
        }
    }

    /// "123 456" / "1234 5678" for readability.
    static func format(_ code: String) -> String {
        guard code.count >= 6 else { return code }
        let mid = code.index(code.startIndex, offsetBy: code.count / 2)
        return code[..<mid] + " " + code[mid...]
    }
}

struct CountdownRing: View {
    let remaining: Int
    let period: Int

    var body: some View {
        ZStack {
            Circle().stroke(.quaternary, lineWidth: 2.5)
            Circle()
                .trim(from: 0, to: CGFloat(remaining) / CGFloat(period))
                .stroke(remaining <= 5 ? Color.orange : Color.accentColor,
                        style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text("\(remaining)").font(.system(size: 8, weight: .medium).monospacedDigit())
        }
        .frame(width: 20, height: 20)
        .accessibilityLabel("\(remaining) seconds left")
    }
}
