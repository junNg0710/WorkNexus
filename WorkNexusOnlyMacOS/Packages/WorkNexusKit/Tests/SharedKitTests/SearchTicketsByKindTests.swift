import CoreDomain
import XCTest
@testable import SharedKit

final class SearchTicketsByKindTests: XCTestCase {
    private func t(_ id: String, _ key: String, _ title: String, type: String?, daysAgo: Double = 0) -> Ticket {
        makeTicket(id, key: key, title: title, updated: Date(timeIntervalSince1970: 1_000_000 - daysAgo * 86_400), type: type)
    }

    func testSortsMatchesIntoBugsTasksAndOthers() {
        let found = SearchTicketsByKind()(tickets: [t("1", "10", "Login crash", type: "bug"), t("2", "11", "Login screen", type: "task"),
                                                   t("3", "#12", "Login epic", type: "issue"), t("4", "13", "Payments", type: "bug")], query: "login")
        XCTAssertEqual(found.bugs.map(\.id), ["1"])
        XCTAssertEqual(found.tasks.map(\.id), ["2"])
        XCTAssertEqual(found.others.map(\.id), ["3"])
    }

    func testAnIdComesFirstWithOrWithoutItsHash() {
        let tickets = [t("a", "1500", "Old", type: "bug", daysAgo: 9), t("b", "150", "Something 150", type: "bug"), t("c", "#15", "Other", type: "bug")]
        XCTAssertEqual(SearchTicketsByKind()(tickets: tickets, query: "#150").bugs.map(\.id), ["b", "a"])
        XCTAssertEqual(SearchTicketsByKind()(tickets: tickets, query: "15").bugs.map(\.id), ["c", "b", "a"])
    }

    func testTitleTiersThenTheNewestFirst() {
        let tickets = [t("contains", "1", "Relogin fails", type: "task", daysAgo: 2), t("word-old", "2", "Login old", type: "task", daysAgo: 5),
                       t("word-new", "3", "Login new", type: "task", daysAgo: 1), t("words", "4", "Fails to log in", type: "task")]
        XCTAssertEqual(SearchTicketsByKind()(tickets: tickets, query: "login").tasks.map(\.id), ["word-new", "word-old", "contains"])
        XCTAssertEqual(SearchTicketsByKind()(tickets: tickets, query: "log fails").tasks.map(\.id), ["words", "contains"])
    }

    func testNothingTypedListsEveryTicketLatestFirst() {
        let found = SearchTicketsByKind()(tickets: [t("old", "1", "A", type: "bug", daysAgo: 3), t("new", "2", "B", type: "bug")], query: " ")
        XCTAssertEqual(found.bugs.map(\.id), ["new", "old"])
    }

    func testLooksLikeKey() {
        XCTAssertTrue(SearchTicketsByKind.looksLikeKey("#15065"))
        XCTAssertTrue(SearchTicketsByKind.looksLikeKey("15065"))
        XCTAssertFalse(SearchTicketsByKind.looksLikeKey("login"))
        XCTAssertFalse(SearchTicketsByKind.looksLikeKey("#"))
    }
}
