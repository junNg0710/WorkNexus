/// Not in the Flutter app.
import Foundation

/// Which row of a searched list the keyboard is on: ↑ / ↓ move it, Return picks it. A highlight belongs to the search
/// it was moved for: once the search changes, the first match is highlighted again, so Return after typing a name
/// picks the best match and not a row the typing has moved.
public struct ListHighlight: Equatable, Sendable {
    private var index = 0
    private var query = ""

    public init() {}

    /// The row highlighted while the search is `query`.
    public func row(for query: String) -> Int { query == self.query ? index : 0 }

    /// ↑ (-1) / ↓ (+1) over `count` matches of `query`, kept on the list.
    public mutating func move(_ by: Int, count: Int, query: String) {
        index = min(max(row(for: query) + by, 0), max(count - 1, 0))
        self.query = query
    }

    /// The row Return picks among `count` matches of `query`; nil when nothing matches.
    public func pick(count: Int, query: String) -> Int? {
        let at = row(for: query)
        return at < count ? at : nil
    }
}
