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
                list.disabled(model.isEditingAccounts)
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
        .alert("Delete \(deleting?.displayTitle ?? "")?", isPresented: Binding(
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
                header("\(accounts.count) matches")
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

    private func header(_ title: LocalizedStringResource) -> some View {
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

    /// Selected and filled with the accent. A theme that outlines its selection never fills it.
    private var isFilled: Bool { isSelected && !Theme.outlinesSelection }

    var body: some View {
        let density = Theme.density
        let isCompact = density == .compact
        return HStack(spacing: isCompact ? 8 : 10) {
            if isCopied {
                CopiedMark(size: density.tileSize, cornerRadius: density.tileRadius, fontSize: density.tileFontSize)
            } else {
                MonogramTile(title: account.displayTitle, size: density.tileSize, cornerRadius: density.tileRadius,
                             fontSize: density.tileFontSize, onAccent: isFilled)
            }
            // Compact sets the subtitle beside the title; it gives way first when space runs out.
            let labels = isCompact ? AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 6))
                                   : AnyLayout(VStackLayout(alignment: .leading, spacing: 1))
            labels {
                Text(account.displayTitle)
                    .font(Theme.font(13, weight: .semibold))
                    .foregroundStyle(isFilled ? Theme.onAccent : Theme.fg)
                    .lineLimit(1)
                    .layoutPriority(1)
                if !account.displaySubtitle.isEmpty {
                    Text(account.displaySubtitle)
                        .font(Theme.font(11.5))
                        .foregroundStyle(isFilled ? Theme.onAccent2 : Theme.fg2)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 4)
            if isCopied {
                Text("Copied").font(Theme.font(12, weight: .semibold)).foregroundStyle(Theme.ok)
            } else if showsHover || isTopMatch {
                // Only the hovered row (or the top search match) computes a code and ticks once a second.
                CodeView(account: account, onAccent: isFilled)
            }
        }
        .padding(.horizontal, isCompact ? 6 : 8)
        .frame(height: density.rowHeight)
        .background {
            let shape = RoundedRectangle(cornerRadius: Theme.radius(8))
            ZStack {
                // Hides the backdrop: a digit of the Matrix rain must not fall next to a code.
                if isSelected, Theme.backdrop != nil { shape.fill(Theme.panel) }
                shape.fill(rowBackground).themeGlow(isFilled, radius: 6)
            }
        }
        .overlay {
            let shape = RoundedRectangle(cornerRadius: Theme.radius(8))
            if isSelected, !isFilled {
                shape.strokeBorder(Theme.accentStyle(for: account.displayTitle), lineWidth: 1.5).themeGlow()
            } else if isCopied, Theme.outlinesAccounts {
                shape.strokeBorder(Theme.ok, lineWidth: 1.5)
            }
        }
        // The gap between rows belongs to the hit area, so hover never drops out between them.
        .padding(.vertical, 0.5)
        .contentShape(.rect)
        .onHover { isHovered = $0 }
        .onTapGesture {
            model.copyCode(for: account, onCopied: onCopied)
        }
        .help("Click to copy the code")
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { model.copyCode(for: account, onCopied: onCopied) }
    }

    private var rowBackground: Color {
        if isCopied { return Theme.okSoft }
        if isFilled { return Theme.accent }
        if isSelected, Theme.outlinesAccounts { return .clear } // the outline is enough
        return showsHover || isSelected ? Theme.hover : .clear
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
            if model.isPanelVisible || BuildInfo.isDemoCapture {
                CodeDigits(text: model.cachedCode(for: account, at: now).map(Self.format),
                           digits: account.parameters.digits,
                           onAccent: onAccent, stacked: stacked, expiring: remaining <= 5)
                    .equatable()
                    .id(TOTP.counter(at: now, period: period)) // Retry a failed protected frame with each new code.
            }
            switch Theme.countdown {
            case .ring: CountdownRing(remaining: remaining, period: period, onAccent: onAccent,
                                      style: Theme.accentStyle(for: account.displayTitle))
            case .segments: CountdownSegments(remaining: remaining, period: period, onAccent: onAccent)
            }
        }
        .task(id: model.isPanelVisible) {
            now = Date()
            guard model.isPanelVisible else { return }
            for await _ in MenuProofTicks.every(1) { now = Date() }
        }
        .task(id: model.isPanelVisible ? CodeLoad(counter: TOTP.counter(at: now, period: period),
                                                  keepOpenUntil: model.keepOpenUntil) : nil) {
            if model.isPanelVisible { await model.loadCode(for: account) }
        }
    }

    /// What the code on screen was loaded for. Starting or extending "keep open" replaces the
    /// session and drops its codes, so the code has to load again before the next one is due.
    private struct CodeLoad: Equatable {
        let counter: UInt64
        let keepOpenUntil: Date?
    }

    /// "123 456" / "1234 5678" for readability.
    static func format(_ code: String) -> String {
        guard code.count >= 6 else { return code }
        let mid = code.index(code.startIndex, offsetBy: code.count / 2)
        return code[..<mid] + " " + code[mid...]
    }
}

/// Render only when the code or its styling changes. The countdown still ticks independently.
private struct CodeDigits: View, Equatable {
    let text: String?
    let digits: Int
    let onAccent: Bool
    let stacked: Bool
    let expiring: Bool
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.displayScale) private var scale
    @State private var failed = false

    nonisolated static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.text == rhs.text && lhs.digits == rhs.digits && lhs.onAccent == rhs.onAccent
            && lhs.stacked == rhs.stacked && lhs.expiring == rhs.expiring
    }

    private func label(_ text: String) -> some View {
        Text(verbatim: text)
            .font(Theme.mono(stacked ? 13.5 : Theme.density.codeFontSize))
            .lineLimit(1)
            .minimumScaleFactor(stacked ? 0.8 : 1)
            .foregroundStyle(onAccent ? AnyShapeStyle(Theme.onAccent)
                : expiring ? AnyShapeStyle(Theme.expiring) : Theme.codeStyle)
            .themeGlow(!onAccent)
    }

    var body: some View {
        // The same monospaced placeholder sizes both loading and protected
        // content. Rows reserve the full width; tiles can scale down to fit.
        label(digits == 8 ? "0000 0000" : "000 000")
            .fixedSize(horizontal: !stacked, vertical: true)
            .hidden()
            .overlay {
                if let text {
                    #if DEBUG
                    // Off-screen README captures use only the demo model and need ordinary text.
                    if BuildInfo.isDemoCapture { label(text) } else { protectedDigits(text) }
                    #else
                    protectedDigits(text)
                    #endif
                }
            }
    }

    @ViewBuilder private func protectedDigits(_ text: String) -> some View {
        let inset: CGFloat = Theme.glow != nil && !onAccent ? 8 : 0
        if !failed, let image = render(text, inset: inset) {
            ProtectedImage(image: image) { failed = true }
                .frame(maxWidth: CGFloat(image.width) / scale)
                .frame(height: CGFloat(image.height) / scale)
                .padding(-inset)
                .allowsHitTesting(false)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: text))
        } else {
            // Copy remains available even if a protected frame cannot be displayed.
            Image(systemName: "eye.slash").accessibilityHidden(true)
        }
    }

    private func render(_ text: String, inset: CGFloat) -> CGImage? {
        let renderer = ImageRenderer(content: label(text).padding(inset).environment(\.colorScheme, colorScheme))
        renderer.scale = scale
        return renderer.cgImage
    }
}

struct CountdownRing: View {
    let remaining: Int
    let period: Int
    var onAccent = false
    /// The ring's colour until the last seconds, off an accent fill.
    let style: AnyShapeStyle

    var body: some View {
        let color = onAccent ? AnyShapeStyle(Theme.onAccent)
            : remaining <= 5 ? AnyShapeStyle(Theme.expiring) : style
        ZStack {
            Circle().stroke(onAccent ? Theme.onAccentTrack : Theme.edge, lineWidth: 2.2)
            Circle()
                .trim(from: 0, to: CGFloat(remaining) / CGFloat(period))
                .stroke(color, style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text(verbatim: "\(remaining)")
                .font(.system(size: 9.5, weight: .bold).monospacedDigit())
                .foregroundStyle(color)
        }
        .frame(width: 22, height: 22)
        .padding(1)
        .themeGlow(!onAccent)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(remaining) seconds left")
    }
}

/// The countdown as a row of blocks that go out one by one, with the seconds left beside it.
struct CountdownSegments: View {
    let remaining: Int
    let period: Int
    var onAccent = false

    /// Few enough to leave room for the account name; five seconds each at the usual 30.
    private static let count = 6

    var body: some View {
        let color = onAccent ? Theme.onAccent : remaining <= 5 ? Theme.expiring : Theme.accentText
        // Rounded up, so the last block stays lit until the code changes.
        let lit = (remaining * Self.count + period - 1) / max(period, 1)
        HStack(spacing: 5) {
            HStack(spacing: 1.5) {
                ForEach(0..<Self.count, id: \.self) { index in
                    Rectangle()
                        .fill(index < lit ? color : onAccent ? Theme.onAccentTrack : Theme.edge)
                        .frame(width: 2.5, height: 9)
                }
            }
            Text(verbatim: "\(remaining)")
                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                .foregroundStyle(color)
                // Room for two digits, so the blocks don't shift under ten seconds.
                .frame(width: 13, alignment: .trailing)
        }
        .frame(height: 24)
        .themeGlow(!onAccent)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(remaining) seconds left")
    }
}
