/// Not in the Flutter app.
import CoreDomain
import Foundation

/// Asks the servers of the workspace's accounts for the tickets a search names. The app's search looks through what
/// this Mac has stored - the tickets assigned to the account and the pages of lists that were opened - which is a part
/// of what a server has: a bug nobody listed here was not found, by its number or by its title.
public struct SearchServerTickets: Sendable {
    /// How many each account is asked for: in "All", and on the tab of one kind.
    public static let few = 10, most = 30
    private let sync: AccountSyncService
    public init(_ sync: AccountSyncService) { self.sync = sync }

    /// Whether `query` is worth a round to the servers: a ticket's number, or two characters at least.
    public static func asks(_ query: String) -> Bool {
        let typed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return SearchTicketsByKind.looksLikeKey(typed) || typed.count >= 2
    }

    /// Every account at once, their tickets in the accounts' order and each account's best first. Fails only when no
    /// account answered (offline, signed out): what the others found is still worth listing.
    public func callAsFunction(accounts: [Account], query: String, kinds: [String] = [], limit: Int = SearchServerTickets.few) async -> Outcome<[Ticket]> {
        guard Self.asks(query), !accounts.isEmpty else { return .success([]) }
        let sync = sync
        let answers = await withTaskGroup(of: (Int, Outcome<[Ticket]>).self) { group in
            for (at, account) in accounts.enumerated() {
                group.addTask { (at, await sync.searchServer(account: account, query: query, kinds: kinds, limit: limit)) }
            }
            var all: [(Int, Outcome<[Ticket]>)] = []
            for await answer in group { all.append(answer) }
            return all.sorted { $0.0 < $1.0 }.map(\.1)
        }
        var found: [Ticket] = []
        var failure: Failure?
        var answered = false
        for answer in answers {
            switch answer {
            case .success(let tickets): found += tickets; answered = true
            case .failure(let f): failure = failure ?? f
            }
        }
        if !answered, let failure { return .failure(failure) }
        return .success(found)
    }
}
