import CoreUI
import XCTest

/// The keyboard's row in a searched list (`ListHighlight`): ↑ / ↓ stay on the list, and a new search starts at the top.
final class ListHighlightTests: XCTestCase {
    func testStartsAtTheFirstMatch() {
        let h = ListHighlight()
        XCTAssertEqual(h.row(for: ""), 0)
        XCTAssertEqual(h.pick(count: 3, query: "a"), 0)
        XCTAssertNil(h.pick(count: 0, query: "a"), "nothing matches: Return picks nothing")
    }

    func testMovesStayOnTheList() {
        var h = ListHighlight()
        h.move(-1, count: 3, query: "a")
        XCTAssertEqual(h.row(for: "a"), 0)
        h.move(1, count: 3, query: "a"); h.move(1, count: 3, query: "a"); h.move(1, count: 3, query: "a")
        XCTAssertEqual(h.row(for: "a"), 2)
        XCTAssertEqual(h.pick(count: 3, query: "a"), 2)
    }

    func testANewSearchStartsAtTheTopAgain() {
        var h = ListHighlight()
        h.move(1, count: 3, query: "a")
        XCTAssertEqual(h.row(for: "ab"), 0)
        XCTAssertEqual(h.pick(count: 1, query: "ab"), 0)
        h.move(1, count: 5, query: "ab")
        XCTAssertEqual(h.row(for: "ab"), 1, "moving from where the new search put it")
    }

    func testAMatchListThatShrankUnderTheHighlightPicksNothing() {
        var h = ListHighlight()
        h.move(2, count: 3, query: "a")
        XCTAssertNil(h.pick(count: 2, query: "a"))
    }
}
