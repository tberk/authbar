import Foundation

/// Pure ordering / search logic for the account list.
public enum AccountList {
    /// Pinned first, then by the user's manual order.
    public static func sorted(_ accounts: [Account]) -> [Account] {
        accounts.sorted {
            if $0.isPinned != $1.isPinned { return $0.isPinned }
            if $0.sortIndex != $1.sortIndex { return $0.sortIndex < $1.sortIndex }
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

    /// Moves rows within one section (pinned or unpinned) and renumbers
    /// `sortIndex` for the whole list. Returns only accounts whose index changed.
    public static func move(in all: [Account], pinned: Bool, from source: IndexSet, to destination: Int) -> [Account] {
        let ordered = sorted(all)
        var section = ordered.filter { $0.isPinned == pinned }
        let others = ordered.filter { $0.isPinned != pinned }
        let moving = source.sorted().map { section[$0] }
        let insertAt = destination - source.filter { $0 < destination }.count
        for i in source.sorted(by: >) { section.remove(at: i) }
        section.insert(contentsOf: moving, at: min(max(0, insertAt), section.count))
        return renumber(pinned ? section + others : others + section, original: all)
    }

    /// Index for an account appended at the end.
    public static func nextSortIndex(_ accounts: [Account]) -> Int {
        (accounts.map(\.sortIndex).max() ?? -1) + 1
    }

    private static func renumber(_ list: [Account], original: [Account]) -> [Account] {
        let before = Dictionary(uniqueKeysWithValues: original.map { ($0.id, $0.sortIndex) })
        var changed: [Account] = []
        for (i, account) in list.enumerated() where before[account.id] != i {
            var a = account
            a.sortIndex = i
            changed.append(a)
        }
        return changed
    }
}
