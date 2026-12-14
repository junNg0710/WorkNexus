/// Not in the Flutter app (its search looked through the stored tickets only).
import CoreDomain
import Foundation

/// The app's search, asked of ZenTao itself: the tickets stored on this Mac are those assigned to the account and the
/// pages of lists that were opened, a part of what the server has.
extension ZenTaoProviderAdapter {
    /// The kinds the search looks for, as the app lists them.
    private static let searched: [ZenTaoType] = [.bug, .task]
    /// The most pages of ZenTao's search one search reads.
    private static let searchPages = 3

    /// A number typed (`7962`, `#7962`) is the bug and the task of that number; words go to ZenTao's own search. Either
    /// way each ticket found is then read whole, as opening it would.
    public func searchTickets(query: String, kinds: [String], limit: Int) async -> Outcome<[Ticket]> {
        await zenGuard {
            let typed = query.trimmingCharacters(in: .whitespacesAndNewlines)
            let types = Self.searched.filter { kinds.isEmpty || kinds.contains($0.rawValue) }
            guard !typed.isEmpty, !types.isEmpty, limit > 0 else { return [] }
            if let number = Self.ticketNumber(typed) {
                return await read(types.map { ZenTaoSearchHit(type: $0.rawValue, id: number) })
            }
            var hits: [ZenTaoSearchHit] = []
            for page in 1...Self.searchPages where hits.count < limit {
                let found = try await client.searchIndex(words: typed, types: types.map(\.rawValue), page: page)
                let fresh = found.filter { !hits.contains($0) }
                hits += fresh
                // The last page, or a server that gave the same page again.
                if found.count < ZenTaoClient.searchPageSize || fresh.isEmpty { break }
            }
            return await read(Array(hits.prefix(limit)))
        }
    }

    /// What is typed when it is a ticket's number and nothing else; nil otherwise.
    static func ticketNumber(_ typed: String) -> String? {
        let digits = typed.hasPrefix("#") ? String(typed.dropFirst()) : typed
        guard !digits.isEmpty, digits.count <= 9, digits.allSatisfy(\.isASCII), digits.allSatisfy(\.isNumber), let n = Int(digits), n > 0 else { return nil }
        return String(n)
    }

    /// The tickets `hits` name, read at once and kept in their order. One that cannot be read - no such number, deleted,
    /// not this account's to see, or the server not answering - is left out.
    private func read(_ hits: [ZenTaoSearchHit]) async -> [Ticket] {
        await withTaskGroup(of: (Int, Ticket?).self) { group in
            for (at, hit) in hits.enumerated() { group.addTask { (at, await self.ticket(hit)) } }
            var read: [(Int, Ticket)] = []
            for await (at, ticket) in group { if let ticket { read.append((at, ticket)) } }
            return read.sorted { $0.0 < $1.0 }.map(\.1)
        }
    }

    private func ticket(_ hit: ZenTaoSearchHit) async -> Ticket? {
        guard let type = ZenTaoType(rawValue: hit.type) else { return nil }
        let stub = Ticket(id: zenTaoTicketId(accountId: accountId, type: hit.type, id: hit.id), accountId: accountId,
                          projectId: "\(accountId):\(hit.type)", providerType: .zentao, externalKey: hit.id,
                          title: "", body: "", priority: .medium, status: .todo, providerStatus: "", sourceHash: "", externalType: type.label)
        guard let entity = try? await fetchDetail(stub), entity.idString == hit.id else { return nil }
        if ["1", "true"].contains(str(entity.json["deleted"]) ?? "") { return nil }
        return normalizeZenTao(entity, type: type, accountId: accountId, baseUrl: client.baseUrl)
    }
}
