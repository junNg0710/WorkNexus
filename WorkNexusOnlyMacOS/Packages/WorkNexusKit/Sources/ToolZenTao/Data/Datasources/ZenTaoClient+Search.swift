/// Not in the Flutter app (its search looked through the stored tickets only).
import Foundation

/// One thing ZenTao's own search found: what it is (`bug`, `task`) and its number. The search tells little more (a title
/// with its marks, a summary), so the ticket itself is read by its number.
struct ZenTaoSearchHit: Equatable, Sendable {
    var type: String
    var id: String
}

extension ZenTaoClient {
    /// How many hits ZenTao lists on a page of its search (`$config->search->recPerPage`).
    static let searchPageSize = 10

    /// One page of ZenTao's full-text search (the search box of its web pages) over `types`, best match first: the classic
    /// `{base}/search-index-{recTotal}-{pageID}.json`, with the words and the kinds posted as its own form posts them.
    /// It looks through the titles, steps and descriptions of every bug and task the account may see, which is far more
    /// than this Mac stores. Nothing is changed on the server. Empty when the reply is not the search's (a login page).
    ///
    /// Posted, not put in the URL: ZenTao drops a `type` list from a URL (its rule for that parameter takes one word), and
    /// then searches documents, stories and cases too - ten a page, the bugs and tasks crowded out.
    func searchIndex(words: String, types: [String], page: Int = 1) async throws -> [ZenTaoSearchHit] {
        var form = ZenTaoForm()
        form.put("words", words)
        form.put("type[]", list: types)
        let res = try await classicPost("search-index-0-\(page)", .form(form), timeout: 30)
        guard let view = classicView(res) else { return [] }
        return listOrMapValues(view["results"]).compactMap(asMap).compactMap { hit in
            guard let type = str(hit["objectType"]), let id = zentaoInt(hit["objectID"]), id > 0 else { return nil }
            return ZenTaoSearchHit(type: type, id: String(id))
        }
    }
}
