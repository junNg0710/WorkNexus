import CoreDomain
import XCTest
@testable import ToolZenTao

/// The app's search asked of ZenTao itself: a ticket's number, or words for ZenTao's own search.
final class ZenTaoSearchTests: XCTestCase {
    /// ZenTao's search page as its `.json` gives it: the hits keyed by their row in the index, best first.
    private func page(_ hits: [(type: String, id: Int)]) -> StubResponse {
        var results = JObject()
        for (at, hit) in hits.enumerated() {
            results.set("\(900 - at)", ["objectType": hit.type, "objectID": "\(hit.id)", "title": "<span class='text-danger'>pay</span> flow", "summary": ""] as JSON)
        }
        return .json(wrapped(["results": results, "words": "pay", "pager": ["recTotal": hits.count]] as JSON))
    }

    private func types(_ request: StubRequest) -> [String] { request.form["type[]"] ?? [] }

    func testANumberTypedIsTheBugAndTheTaskOfThatNumber() async {
        let server = StubServer { req in
            .tokenOr(req) {
                if req.path.hasSuffix("/bugs/7962") { return .json(["id": 7962, "title": "Wallet crash", "status": "active", "product": 3]) }
                if req.path.hasSuffix("/tasks/7962") { return .json(["error": "not found"], status: 404) }
                return .json(["status": "fail"])
            }
        }
        let found = await makeAdapter(server).searchTickets(query: " #7962 ", kinds: [], limit: 10).unwrap() ?? []
        XCTAssertEqual(found.map(\.id), ["zt:bug:7962"])
        XCTAssertEqual(found.first?.title, "Wallet crash")
        XCTAssertEqual(found.first?.externalType, "Bug")
        XCTAssertFalse(server.requests.contains { $0.path.contains("search-index") }, "a number is not searched for, it is read")
    }

    func testWordsGoToZenTaosOwnSearchAndEachHitIsReadWhole() async throws {
        let server = StubServer { [self] req in
            .tokenOr(req, token: "sid") {
                if req.path.hasSuffix("/search-index-0-1.json") { return page([("task", 31), ("bug", 12)]) }
                if req.path.hasSuffix("/tasks/31") { return .json(["id": 31, "name": "Pay flow", "status": "doing"]) }
                if req.path.hasSuffix("/bugs/12") { return .json(["id": 12, "title": "Receipt is blank", "status": "active"]) }
                return .json(["status": "fail"])
            }
        }
        let found = await makeAdapter(server).searchTickets(query: "pay flow", kinds: [], limit: 10).unwrap() ?? []
        XCTAssertEqual(found.map(\.id), ["zt:task:31", "zt:bug:12"], "in the order ZenTao ranked them")
        XCTAssertEqual(found.map(\.title), ["Pay flow", "Receipt is blank"], "a title the words are not in: ZenTao found them in the steps")
        let search = try XCTUnwrap(server.requests.first { $0.path.contains("search-index") })
        // Posted as ZenTao's own search form posts it: a list of kinds in the URL is dropped by ZenTao.
        XCTAssertEqual(search.method, "POST")
        XCTAssertEqual(search.field("words"), "pay flow")
        XCTAssertEqual(types(search), ["bug", "task"])
        XCTAssertEqual(search.query("zentaosid"), "sid")
        XCTAssertNil(search.query("type[]"))
    }

    func testAKindNarrowsItAndPagesAreReadUpToTheLimit() async {
        let server = StubServer { [self] req in
            .tokenOr(req) {
                if req.path.hasSuffix("/search-index-0-1.json") { return page((1...10).map { ("bug", $0) }) }
                if req.path.hasSuffix("/search-index-0-2.json") { return page((11...13).map { ("bug", $0) }) }
                if let id = Int(req.path.split(separator: "/").last ?? ""), req.path.contains("/bugs/") { return .json(["id": id, "title": "Bug \(id)"]) }
                return .json(["status": "fail"])
            }
        }
        let found = await makeAdapter(server).searchTickets(query: "crash", kinds: ["bug"], limit: 12).unwrap() ?? []
        XCTAssertEqual(found.map(\.externalKey), (1...12).map(String.init))
        let searches = server.requests.filter { $0.path.contains("search-index") }
        XCTAssertEqual(searches.count, 2, "the second page is the last: it is short")
        XCTAssertEqual(types(searches[0]), ["bug"])
    }

    func testAHitThatIsDeletedOrCannotBeReadIsLeftOut() async {
        let server = StubServer { [self] req in
            .tokenOr(req) {
                if req.path.contains("search-index") { return page([("bug", 1), ("bug", 2), ("story", 3), ("bug", 4)]) }
                if req.path.hasSuffix("/bugs/1") { return .json(["id": 1, "title": "Gone", "deleted": "1"]) }
                if req.path.hasSuffix("/bugs/2") { return .json(["error": "no access"], status: 403) }
                if req.path.hasSuffix("/bugs/4") { return .json(["id": 4, "title": "Here"]) }
                return .json(["status": "fail"])
            }
        }
        let found = await makeAdapter(server).searchTickets(query: "here", kinds: [], limit: 10).unwrap() ?? []
        XCTAssertEqual(found.map(\.id), ["zt:bug:4"])
    }

    func testNothingTypedAndAKindZenTaoHasNotAskNothing() async {
        let server = StubServer { req in .tokenOr(req) { .json(["status": "fail"]) } }
        let adapter = makeAdapter(server)
        let blank = await adapter.searchTickets(query: "   ", kinds: [], limit: 10).unwrap()
        let other = await adapter.searchTickets(query: "crash", kinds: ["mergerequest"], limit: 10).unwrap()
        XCTAssertEqual(blank, []); XCTAssertEqual(other, [])
        XCTAssertTrue(server.requests.isEmpty)
    }

    func testAReplyThatIsNotTheSearchFindsNothing() async {
        // A session that ended: ZenTao answers with its login page.
        let server = StubServer { req in .tokenOr(req) { .json(wrapped(["title": "Login", "loginExpired": true] as JSON)) } }
        let found = await makeAdapter(server).searchTickets(query: "crash", kinds: [], limit: 10).unwrap()
        XCTAssertEqual(found, [])
    }

    func testOnlyANumberAloneIsATicketsNumber() {
        XCTAssertEqual(ZenTaoProviderAdapter.ticketNumber("7962"), "7962")
        XCTAssertEqual(ZenTaoProviderAdapter.ticketNumber("#0042"), "42")
        for typed in ["", "#", "0", "79 62", "v2", "7962a", "1234567890"] { XCTAssertNil(ZenTaoProviderAdapter.ticketNumber(typed), typed) }
    }
}
