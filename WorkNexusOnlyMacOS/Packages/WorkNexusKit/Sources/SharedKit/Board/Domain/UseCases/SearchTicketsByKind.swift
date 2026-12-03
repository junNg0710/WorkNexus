/// Not in the Flutter app.
import CoreDomain
import Foundation

/// The tickets a search found, best first, sorted into bugs, tasks and the rest (GitLab / GitHub issues, ZenTao stories).
public struct TicketMatches: Sendable, Equatable {
    public var bugs: [Ticket] = []
    public var tasks: [Ticket] = []
    public var others: [Ticket] = []
    public init(bugs: [Ticket] = [], tasks: [Ticket] = [], others: [Ticket] = []) { self.bugs = bugs; self.tasks = tasks; self.others = others }
}

/// The workspace search over the tickets stored on this Mac: by id (with or without its `#`), then by the title - a word
/// starting with what is typed, the text anywhere in it, every word typed somewhere in it. The newest first within a tier.
/// Nothing typed: every ticket, the latest updated first.
public struct SearchTicketsByKind: Sendable {
    public init() {}

    public func callAsFunction(tickets: [Ticket], query: String) -> TicketMatches {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let ranked: [Ticket]
        if q.isEmpty {
            ranked = tickets.sorted(by: Self.newer)
        } else {
            let key = Self.bareKey(q)
            let words = q.split(whereSeparator: \.isWhitespace).map(String.init)
            ranked = tickets.compactMap { t in Self.tier(t, q, key, words).map { (t, $0) } }
                .sorted { $0.1 != $1.1 ? $0.1 < $1.1 : Self.newer($0.0, $1.0) }
                .map(\.0)
        }
        var out = TicketMatches()
        for t in ranked {
            switch t.externalType?.lowercased() {
            case "bug": out.bugs.append(t)
            case "task": out.tasks.append(t)
            default: out.others.append(t)
            }
        }
        return out
    }

    /// Whether what is typed reads as a ticket id (`#123`, `123`): the tickets then come before the chats.
    public static func looksLikeKey(_ query: String) -> Bool {
        let key = bareKey(query.trimmingCharacters(in: .whitespaces))
        return !key.isEmpty && key.allSatisfy(\.isNumber)
    }

    /// How well `t` matches (0 best); nil when it does not.
    private static func tier(_ t: Ticket, _ q: String, _ key: String, _ words: [String]) -> Int? {
        let tKey = bareKey(t.externalKey.lowercased())
        if !key.isEmpty, tKey == key { return 0 }
        if !key.isEmpty, tKey.hasPrefix(key) { return 1 }
        let title = t.title.lowercased()
        if title.split(whereSeparator: \.isWhitespace).contains(where: { $0.hasPrefix(q) }) { return 2 }
        if title.contains(q) { return 3 }
        if words.count > 1, words.allSatisfy({ title.contains($0) }) { return 4 }
        return nil
    }

    private static func bareKey(_ s: String) -> String { s.hasPrefix("#") ? String(s.dropFirst()) : s }

    private static func newer(_ a: Ticket, _ b: Ticket) -> Bool { (a.updatedAt ?? .distantPast) > (b.updatedAt ?? .distantPast) }
}
