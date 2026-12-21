import Foundation

/// Pure ordering / search logic for the account list.
public enum AccountList {
    /// Pinned first in their pinned order, then the rest in the user's manual order.
    public static func sorted(_ accounts: [Account]) -> [Account] {
        accounts.sorted {
            if $0.isPinned != $1.isPinned { return $0.isPinned }
            let (a, b) = $0.isPinned ? (pinOrder($0), pinOrder($1)) : ($0.sortIndex, $1.sortIndex)
            if a != b { return a < b }
            return $0.displayTitle.localizedStandardCompare($1.displayTitle) == .orderedAscending
        }
    }

    /// Case- and diacritic-insensitive match on issuer or account name.
    public static func filter(_ accounts: [Account], query: String) -> [Account] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return accounts }
        let opts: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive]
        return accounts.filter { $0.issuer.range(of: q, options: opts) != nil || $0.name.range(of: q, options: opts) != nil }
    }

    /// Moves rows within one section (pinned or unpinned) and renumbers that
    /// section's order. Pinned accounts keep their place in the unpinned order,
    /// so moving unpinned rows goes around those places. Returns only accounts
    /// whose index changed.
    public static func move(in all: [Account], pinned: Bool, from source: IndexSet, to destination: Int) -> [Account] {
        var section = sorted(all).filter { $0.isPinned == pinned }
        let moving = source.sorted().map { section[$0] }
        let insertAt = destination - source.filter { $0 < destination }.count
        for i in source.sorted(by: >) { section.remove(at: i) }
        section.insert(contentsOf: moving, at: min(max(0, insertAt), section.count))

        if pinned {
            return section.enumerated().compactMap { i, account in
                guard account.pinIndex != i else { return nil }
                var a = account
                a.pinIndex = i
                return a
            }
        }
        // Put the reordered rows back into the unpinned slots, leaving pinned
        // accounts' remembered places where they are.
        var rows = section.makeIterator()
        let home = byHomeOrder(all).map { $0.isPinned ? $0 : rows.next()! }
        return home.enumerated().compactMap { i, account in
            guard account.sortIndex != i else { return nil }
            var a = account
            a.sortIndex = i
            return a
        }
    }

    /// The account with its pin toggled: pinning puts it last among pinned
    /// accounts, and unpinning returns it to its old place in the list.
    public static func togglingPin(_ account: Account, in all: [Account]) -> Account {
        var updated = account
        updated.isPinned.toggle()
        if updated.isPinned {
            let last = all.filter { $0.isPinned && $0.id != account.id }.map(pinOrder).max() ?? -1
            updated.pinIndex = last + 1
        } else {
            updated.pinIndex = nil
        }
        return updated
    }

    /// Moves one account to the place of another in the same section, as when a
    /// tile is dropped on another: the target and everything between shift by
    /// one. Returns only accounts whose index changed; nothing if either id is
    /// unknown, they are the same account, or they sit in different sections.
    public static func move(in all: [Account], id: UUID, onto targetID: UUID) -> [Account] {
        guard id != targetID, let moving = all.first(where: { $0.id == id }) else { return [] }
        let section = sorted(all).filter { $0.isPinned == moving.isPinned }
        guard let from = section.firstIndex(where: { $0.id == id }),
              let target = section.firstIndex(where: { $0.id == targetID }) else { return [] }
        return move(in: all, pinned: moving.isPinned, from: [from], to: target > from ? target + 1 : target)
    }

    /// Keep candidates paired with their secrets in input order. Assign fresh local
    /// indices in each section, never using a file-supplied number as an array index.
    public static func imported(_ candidates: [ImportCandidate], after existing: [Account]) -> [Account] {
        let start = nextSortIndex(existing)
        var nextPin = (existing.filter(\.isPinned).map(pinOrder).max() ?? -1) + 1
        var accounts = candidates.map { candidate in
            let pin = candidate.isPinned ? nextPin : nil
            if candidate.isPinned { nextPin += 1 }
            return Account(issuer: candidate.issuer, name: candidate.name, parameters: candidate.parameters,
                           isPinned: candidate.isPinned, pinIndex: pin)
        }
        let home = candidates.indices.sorted {
            (candidates[$0].homeOrder ?? UInt64($0)) < (candidates[$1].homeOrder ?? UInt64($1))
        }
        for (rank, index) in home.enumerated() { accounts[index].sortIndex = start + rank }
        return accounts
    }

    /// Index for an account appended at the end.
    public static func nextSortIndex(_ accounts: [Account]) -> Int {
        (accounts.map(\.sortIndex).max() ?? -1) + 1
    }

    private static func pinOrder(_ account: Account) -> Int {
        account.pinIndex ?? account.sortIndex
    }

    /// Every account, pinned or not, in the unpinned order.
    private static func byHomeOrder(_ accounts: [Account]) -> [Account] {
        accounts.sorted {
            if $0.sortIndex != $1.sortIndex { return $0.sortIndex < $1.sortIndex }
            return $0.displayTitle.localizedStandardCompare($1.displayTitle) == .orderedAscending
        }
    }
}
