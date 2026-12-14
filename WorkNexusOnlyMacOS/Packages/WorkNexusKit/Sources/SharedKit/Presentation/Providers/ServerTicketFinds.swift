/// Not in the Flutter app.
import CoreDomain
import Foundation

/// What the tickets' servers found for the searches made lately (`SearchServerTickets`), kept a few minutes. The app's
/// search (`WorkspaceSearch`) lists them with what this Mac stores, and the same words searched again - ⌘K opened again
/// with them, a tab picked and left - do not go to the servers twice.
@MainActor
public final class ServerTicketFinds {
    private struct Find { var at: Date; var tickets: [Ticket] }
    /// How long a server's answer stands for the same search, and how many searches are kept.
    private static let keep: TimeInterval = 180
    private static let most = 40

    private let search: SearchServerTickets
    private let now: () -> Date
    private var finds: [String: Find] = [:]

    public init(_ search: SearchServerTickets, now: @escaping () -> Date = Date.init) { self.search = search; self.now = now }

    /// What the servers found for `query` (whatever kinds were asked for), best first.
    public func found(_ query: String) -> [Ticket] {
        let ends = "\n" + Self.folded(query)
        var seen = Set<String>()
        return finds.filter { $0.key.hasSuffix(ends) && fresh($0.value) }.sorted { $0.key < $1.key }
            .flatMap(\.value.tickets).filter { seen.insert($0.id).inserted }
    }

    /// Asks the servers of `accounts`, unless this search was answered a moment ago.
    public func reach(accounts: [Account], query: String, kinds: [String], limit: Int) async -> PlaceSearchReach {
        guard SearchServerTickets.asks(query), !accounts.isEmpty else { return .nothing }
        let key = accounts.map(\.id).joined(separator: ",") + "|" + kinds.joined(separator: ",") + "\n" + Self.folded(query)
        if let had = finds[key], fresh(had) { return .nothing }
        switch await search(accounts: accounts, query: query, kinds: kinds, limit: limit) {
        case .failure: return .failed
        case .success(let tickets):
            // A search given up on (more was typed) may have been cut short: it is not kept as the answer.
            if Task.isCancelled { return .nothing }
            finds[key] = Find(at: now(), tickets: tickets)
            if finds.count > Self.most, let oldest = finds.min(by: { $0.value.at < $1.value.at })?.key { finds[oldest] = nil }
            return tickets.isEmpty ? .nothing : .found
        }
    }

    private func fresh(_ find: Find) -> Bool { now().timeIntervalSince(find.at) < Self.keep }
    private static func folded(_ query: String) -> String { query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
}
