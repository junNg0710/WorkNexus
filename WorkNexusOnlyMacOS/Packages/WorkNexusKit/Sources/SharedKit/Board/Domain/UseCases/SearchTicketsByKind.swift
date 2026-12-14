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
///
/// `found` are the ids a server's own search gave for what is typed (`SearchServerTickets`), best first: it reads the
/// steps and descriptions too, so a ticket it names is listed even when its title says none of the words - after those
/// whose title does, in the server's order.
public struct SearchTicketsByKind: Sendable {
    public init() {}

    /// The tier of a ticket only a server's search names.
    private static let serverTier = 5

    public func callAsFunction(tickets: [Ticket], query: String, found: [String] = []) -> TicketMatches {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let ranked: [Ticket]
        if q.isEmpty {
            ranked = tickets.sorted(by: Self.newer)
        } else {
            let key = Self.bareKey(q)
            let words = q.split(whereSeparator: \.isWhitespace).map(String.init)
            let place = Dictionary(found.enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
            ranked = tickets.compactMap { t in (Self.tier(t, q, key, words) ?? (place[t.id] == nil ? nil : Self.serverTier)).map { (t, $0) } }
                .sorted { a, b in
                    if a.1 != b.1 { return a.1 < b.1 }
                    if a.1 == Self.serverTier, let x = place[a.0.id], let y = place[b.0.id], x != y { return x < y }
                    return Self.newer(a.0, b.0)
                }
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
