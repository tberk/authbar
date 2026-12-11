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
        Group {
            if model.settings.layout == .tiles {
                AccountGridView(accounts: accounts, onCopied: onCopied) { accountMenu(for: $0) }
            } else {
                list
            }
        }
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

    private var list: some View {
        let pinned = accounts.filter(\.isPinned)
        let others = accounts.filter { !$0.isPinned }
        // Headers are plain rows: List section headers bring their own separator and inset.
        return List {
            if model.isSearching {
                // One flat list while searching: the first row is what Return copies.
                header(accounts.count == 1 ? "1 match" : "\(accounts.count) matches")
                rows(accounts, pinned: false)
            } else {
                if !pinned.isEmpty {
                    header("Pinned")
                    rows(pinned, pinned: true)
                    if !others.isEmpty { header("Accounts") }
                }
                rows(others, pinned: false)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .environment(\.defaultMinListRowHeight, 30)
    }

    @ViewBuilder
    private func accountMenu(for account: Account) -> some View {
        Button(account.isPinned ? "Unpin" : "Pin to Top") { model.togglePin(account) }
        Button("Rename…") {
            renameIssuer = account.issuer
            renameName = account.name
            renaming = account
        }
        Divider()
        Button("Delete…", role: .destructive) { deleting = account }
    }

    private func header(_ title: String) -> some View {
        SectionLabel(title, size: 11)
            .padding(.horizontal, 8)
            .padding(.top, 8)
            .padding(.bottom, 5)
            .frame(maxWidth: .infinity, minHeight: Theme.density.headerHeight, alignment: .bottomLeading)
            .listRowInsets(EdgeInsets())
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
    }

    @ViewBuilder
    private func rows(_ list: [Account], pinned: Bool) -> some View {
        ForEach(list) { account in
            AccountRow(account: account, isTopMatch: model.isSearching && account.id == accounts.first?.id,
                       onCopied: onCopied)
                .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
                .contextMenu { accountMenu(for: account) }
        }
        // Manual reordering only makes sense on the unfiltered list.
        .onMove(perform: model.isSearching ? nil : { model.move(pinned: pinned, from: $0, to: $1) })
    }
}

struct AccountRow: View {
    @Environment(AppModel.self) private var model
    let account: Account
    var isTopMatch = false
    let onCopied: () -> Void
    @State private var isHovered = false

    private var isCopied: Bool { model.copiedAccountID == account.id }

    private var showsHover: Bool {
        #if DEBUG
        if model.demoHoveredID == account.id { return true }
        #endif
        return isHovered
    }

    /// The accent-filled row, like the highlighted item of a menu. While
    /// searching that is the top match (what Return copies), so a hovered row
    /// only gets a wash and never looks like a second selection.
    private var isSelected: Bool {
        guard !isCopied else { return false }
        return model.isSearching ? isTopMatch : showsHover
    }

    var body: some View {
        let density = Theme.density
        let isCompact = density == .compact
        return HStack(spacing: isCompact ? 8 : 10) {
            if isCopied {
                Image(systemName: "checkmark")
                    .font(Theme.font(density.tileFontSize, weight: .bold))
                    .foregroundStyle(Theme.okSoft)
                    .frame(width: density.tileSize, height: density.tileSize)
                    .background(Theme.ok, in: .rect(cornerRadius: Theme.radius(density.tileRadius)))
                    .accessibilityHidden(true)
            } else {
                MonogramTile(title: account.displayTitle, size: density.tileSize, cornerRadius: density.tileRadius,
                             fontSize: density.tileFontSize, onAccent: isSelected)
            }
            // Compact sets the subtitle beside the title; it gives way first when space runs out.
            let labels = isCompact ? AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 6))
                                   : AnyLayout(VStackLayout(alignment: .leading, spacing: 1))
            labels {
                Text(account.displayTitle)
                    .font(Theme.font(13, weight: .semibold))
                    .foregroundStyle(isSelected ? Theme.onAccent : Theme.fg)
                    .lineLimit(1)
                    .layoutPriority(1)
                if !account.displaySubtitle.isEmpty {
                    Text(account.displaySubtitle)
                        .font(Theme.font(11.5))
                        .foregroundStyle(isSelected ? Theme.onAccent2 : Theme.fg2)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 4)
            if isCopied {
                Text("Copied").font(Theme.font(12, weight: .semibold)).foregroundStyle(Theme.ok)
            } else if showsHover || isTopMatch {
                // Only the hovered row (or the top search match) computes a code and ticks once a second.
                CodeView(account: account, onAccent: isSelected)
            }
        }
        .padding(.horizontal, isCompact ? 6 : 8)
        .frame(height: density.rowHeight)
        .background(rowBackground, in: .rect(cornerRadius: Theme.radius(8)))
        // The gap between rows belongs to the hit area, so hover never drops out between them.
        .padding(.vertical, 0.5)
        .contentShape(.rect)
        .onHover { isHovered = $0 }
        .onTapGesture {
            if model.copyCode(for: account) { onCopied() }
        }
        .help("Click to copy the code")
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { if model.copyCode(for: account) { onCopied() } }
    }

    private var rowBackground: Color {
        if isCopied { return Theme.okSoft }
        if isSelected { return Theme.accent }
        return showsHover ? Theme.hover : .clear
    }
}

struct CodeView: View {
    @Environment(AppModel.self) private var model
    let account: Account
    /// Drawn on an accent-filled row.
    var onAccent = false
    /// A tile stacks the countdown under a smaller code; a row sets them side by side.
    var stacked = false
    @State private var now = Date()

    var body: some View {
        let period = account.parameters.period
        let remaining = TOTP.secondsRemaining(at: now, period: period)
        let layout = stacked ? AnyLayout(VStackLayout(spacing: 5)) : AnyLayout(HStackLayout(spacing: 9))
        layout {
            Text(Self.format(model.code(for: account, at: now) ?? ""))
                .font(Theme.mono(stacked ? 13.5 : Theme.density.codeFontSize))
                // An 8-digit code is a little wider than a tile.
                .lineLimit(1)
                .minimumScaleFactor(stacked ? 0.8 : 1)
                .foregroundStyle(onAccent ? Theme.onAccent : remaining <= 5 ? Theme.expiring : Theme.fg)
            CountdownRing(remaining: remaining, period: period, onAccent: onAccent)
        }
        .task(id: model.isPanelVisible) {
            now = Date()
            guard model.isPanelVisible else { return }
            for await _ in MenuProofTicks.every(1) { now = Date() }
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
    var onAccent = false

    var body: some View {
        let color = onAccent ? Theme.onAccent : remaining <= 5 ? Theme.expiring : Theme.accentText
        ZStack {
            Circle().stroke(onAccent ? Theme.onAccentTrack : Theme.edge, lineWidth: 2.2)
            Circle()
                .trim(from: 0, to: CGFloat(remaining) / CGFloat(period))
                .stroke(color, style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text("\(remaining)")
                .font(.system(size: 9.5, weight: .bold).monospacedDigit())
                .foregroundStyle(color)
        }
        .frame(width: 22, height: 22)
        .padding(1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(remaining) seconds left")
    }
}
