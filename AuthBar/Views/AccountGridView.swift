import AuthBarCore
import SwiftUI
import UniformTypeIdentifiers

/// The panel's accounts as a grid of square tiles. A tile shows the account's
/// monogram and title; hovering it swaps the monogram for the code and countdown.
/// `menu` builds a tile's context menu, shared with the list layout.
struct AccountGridView<Menu: View>: View {
    @Environment(AppModel.self) private var model
    let accounts: [Account]
    let onCopied: () -> Void
    @ViewBuilder let menu: (Account) -> Menu

    /// The tile being dragged, and the one it is over.
    @State private var draggingID: UUID?
    @State private var dropTargetID: UUID?

    private static var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: spacing), count: 4)
    }

    private static var spacing: CGFloat { 6 }

    var body: some View {
        let pinned = accounts.filter(\.isPinned)
        let others = accounts.filter { !$0.isPinned }
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if model.isSearching {
                    // One flat grid while searching: the first tile is what Return copies.
                    header("\(accounts.count) matches")
                    grid(accounts)
                } else if pinned.isEmpty {
                    grid(others).padding(.top, 8)
                } else {
                    header("Pinned")
                    grid(pinned)
                    if !others.isEmpty {
                        header("Accounts")
                        grid(others)
                    }
                }
            }
            .padding(.horizontal, 12) // in line with the search field and the bottom bar
            .padding(.bottom, 12)
            // Not the scroll view itself: disabled, it hides its scroll bar and the tiles change size.
            .disabled(model.isEditingAccounts)
        }
        // A drag that ended outside the grid never reports back; don't let it linger.
        .onChange(of: model.isPanelVisible) {
            draggingID = nil
            dropTargetID = nil
        }
    }

    private func header(_ title: LocalizedStringResource) -> some View {
        SectionLabel(title, size: 11)
            .padding(.top, 8)
            .padding(.bottom, 5)
            .frame(maxWidth: .infinity, minHeight: Theme.density.headerHeight, alignment: .bottomLeading)
    }

    /// One section. Tiles can be dragged within it, except while searching:
    /// manual order only makes sense on the unfiltered list.
    private func grid(_ section: [Account]) -> some View {
        let canReorder = !model.isSearching && section.count > 1
        let ids = Set(section.map(\.id))
        return LazyVGrid(columns: Self.columns, spacing: Self.spacing) {
            ForEach(Array(section.enumerated()), id: \.element.id) { index, account in
                AccountTile(account: account, isTopMatch: model.isSearching && index == 0,
                            isDropTarget: dropTargetID == account.id, onCopied: onCopied)
                    .contextMenu { menu(account) }
                    .modifier(TileReordering(
                        account: account, isEnabled: canReorder, sectionIDs: ids,
                        previous: index > 0 ? section[index - 1].id : nil,
                        next: index < section.count - 1 ? section[index + 1].id : nil,
                        draggingID: $draggingID, dropTargetID: $dropTargetID,
                        move: { model.move($0, onto: $1) }))
            }
        }
    }
}

/// Drag and drop within one section, with the same moves as VoiceOver actions.
private struct TileReordering: ViewModifier {
    let account: Account
    let isEnabled: Bool
    let sectionIDs: Set<UUID>
    let previous: UUID?
    let next: UUID?
    @Binding var draggingID: UUID?
    @Binding var dropTargetID: UUID?
    let move: (_ id: UUID, _ targetID: UUID) -> Void

    @ViewBuilder
    func body(content: Content) -> some View {
        if isEnabled {
            content
                .onDrag {
                    draggingID = account.id
                    // The drag carries nothing: which tile is moving stays in this
                    // view, and the empty item is visible to AuthBar alone.
                    let provider = NSItemProvider()
                    provider.registerDataRepresentation(forTypeIdentifier: UTType.data.identifier,
                                                        visibility: .ownProcess) { completion in
                        completion(Data(), nil)
                        return nil
                    }
                    return provider
                }
                .onDrop(of: [.data], delegate: TileDropDelegate(
                    targetID: account.id, sectionIDs: sectionIDs,
                    draggingID: $draggingID, dropTargetID: $dropTargetID, move: move))
                .accessibilityActions {
                    if let previous { Button("Move Earlier") { move(account.id, previous) } }
                    if let next { Button("Move Later") { move(account.id, next) } }
                }
        } else {
            content
        }
    }
}

private struct TileDropDelegate: DropDelegate {
    let targetID: UUID
    let sectionIDs: Set<UUID>
    @Binding var draggingID: UUID?
    @Binding var dropTargetID: UUID?
    let move: (_ id: UUID, _ targetID: UUID) -> Void

    /// Only a tile from the same section can land here.
    func validateDrop(info: DropInfo) -> Bool {
        guard let draggingID else { return false }
        return draggingID != targetID && sectionIDs.contains(draggingID)
    }

    func dropEntered(info: DropInfo) {
        if validateDrop(info: info) { dropTargetID = targetID }
    }

    func dropExited(info: DropInfo) {
        if dropTargetID == targetID { dropTargetID = nil }
    }

    func dropUpdated(info: DropInfo) -> DropProposal? { DropProposal(operation: .move) }

    func performDrop(info: DropInfo) -> Bool {
        defer {
            draggingID = nil
            dropTargetID = nil
        }
        guard validateDrop(info: info), let draggingID else { return false }
        move(draggingID, targetID)
        return true
    }
}

/// One account as a square. The monogram and account name give way to the code
/// while the tile is hovered, or while it is the top search match.
struct AccountTile: View {
    @Environment(AppModel.self) private var model
    let account: Account
    var isTopMatch = false
    /// Another tile is being dragged over this one.
    var isDropTarget = false
    let onCopied: () -> Void
    @State private var isHovered = false

    private static let monogramSize: CGFloat = 26
    private static let monogramRadius: CGFloat = 7
    private static let titleFontSize: CGFloat = 11.5
    private static let subtitleFontSize: CGFloat = 10

    private var isCopied: Bool { model.copiedAccountID == account.id }

    private var showsHover: Bool {
        #if DEBUG
        if model.demoHoveredID == account.id { return true }
        #endif
        return isHovered
    }

    private var showsCode: Bool { !isCopied && (showsHover || isTopMatch) }

    /// The accent-filled tile: the hovered one, or the top match while
    /// searching, where a hovered tile only gets a wash (see `AccountRow`).
    private var isSelected: Bool {
        guard !isCopied else { return false }
        return model.isSearching ? isTopMatch : showsHover
    }

    /// Selected and filled with the accent. A theme that outlines its selection never fills it.
    private var isFilled: Bool { isSelected && !Theme.outlinesSelection }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.radius(8))
        // The clear square sets the size; the content is laid over it.
        return Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                VStack(spacing: showsCode ? 3 : 5) {
                    if isCopied {
                        CopiedMark(size: Self.monogramSize, cornerRadius: Self.monogramRadius, fontSize: 12)
                        Text("Copied")
                            .font(Theme.font(Self.titleFontSize, weight: .semibold))
                            .foregroundStyle(Theme.ok)
                    } else if showsCode {
                        // Only these tiles compute a code and tick once a second.
                        // The title stays, so it is clear whose code this is.
                        Text(account.displayTitle)
                            .font(Theme.font(10.5, weight: .medium))
                            .foregroundStyle(isFilled ? Theme.onAccent2 : Theme.fg2)
                            .lineLimit(1)
                        CodeView(account: account, onAccent: isFilled, stacked: true)
                    } else {
                        MonogramTile(title: account.displayTitle, size: Self.monogramSize,
                                     cornerRadius: Self.monogramRadius, fontSize: 12)
                        VStack(spacing: 1) {
                            Text(account.displayTitle)
                                .font(Theme.font(Self.titleFontSize, weight: .semibold))
                                .foregroundStyle(Theme.fg)
                                .lineLimit(1)
                                .minimumScaleFactor(0.9)
                            // Usually cut short, but enough to tell apart two
                            // accounts at the same issuer; the tooltip has it in full.
                            if !account.displaySubtitle.isEmpty {
                                Text(account.displaySubtitle)
                                    .font(Theme.font(Self.subtitleFontSize))
                                    .foregroundStyle(Theme.fg2)
                                    .lineLimit(1)
                                    .truncationMode(.tail)
                            }
                        }
                    }
                }
                .padding(.horizontal, 5)
            }
            .background { shape.fill(Theme.surface).cardShadow().overlay { shape.fill(fill) }.themeGlow(isFilled, radius: 6) }
            .overlay {
                if isDropTarget {
                    shape.strokeBorder(Theme.accentText, lineWidth: 2)
                } else if isSelected, !isFilled {
                    shape.strokeBorder(Theme.accentStyle(for: account.displayTitle), lineWidth: 1.5).themeGlow()
                } else if isCopied, Theme.outlinesAccounts {
                    shape.strokeBorder(Theme.ok, lineWidth: 1.5)
                } else if !isSelected && !isCopied {
                    shape.strokeBorder(Theme.line)
                }
            }
            .contentShape(.rect)
            .onHover { isHovered = $0 }
            .onTapGesture(perform: copy)
            // The account name is truncated on the tile, so the tooltip carries it in full.
            .help(account.displaySubtitle.isEmpty
                ? "Click to copy the code"
                : "\(account.displayTitle), \(account.displaySubtitle). Click to copy the code")
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(account.displaySubtitle.isEmpty
                ? account.displayTitle
                : "\(account.displayTitle), \(account.displaySubtitle)")
            .accessibilityValue(isCopied ? Text("Copied") : Text(verbatim: ""))
            .accessibilityHint("Copies the code")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction(.default, copy)
    }

    private var fill: Color {
        if isCopied { return Theme.okSoft }
        if isFilled { return Theme.accent }
        if isSelected, Theme.outlinesAccounts { return .clear } // the outline is enough
        return showsHover || isSelected ? Theme.hover : .clear
    }

    private func copy() {
        model.copyCode(for: account, onCopied: onCopied)
    }
}
