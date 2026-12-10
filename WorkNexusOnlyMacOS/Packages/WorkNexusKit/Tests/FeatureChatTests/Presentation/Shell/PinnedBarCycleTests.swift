import AppKit
import SwiftUI
import XCTest
@testable import FeatureChat

/// The pinned bar under the chat header: which pin it shows, where it rolls to, when it shows at all (as tbchat's banner).
@MainActor
final class PinnedBarCycleTests: XCTestCase {
    func testRollsThroughThePinsAndBackToTheNewest() {
        var cycle = PinnedBarCycle()
        cycle.update(count: 3)
        XCTAssertEqual(cycle.index, 0)
        XCTAssertEqual(cycle.next, 1)
        cycle.advance()
        XCTAssertEqual(cycle.index, 1)
        XCTAssertEqual(cycle.next, 2)
        cycle.advance()
        XCTAssertEqual(cycle.index, 2)
        XCTAssertEqual(cycle.next, 0, "after the oldest comes the newest again")
        cycle.advance()
        XCTAssertEqual(cycle.index, 0)
    }

    func testOnePinOrNoneDoesNotRoll() {
        var cycle = PinnedBarCycle()
        XCTAssertFalse(cycle.rolls)
        XCTAssertNil(cycle.next)
        cycle.advance()
        XCTAssertEqual(cycle.index, 0)
        cycle.update(count: 1)
        XCTAssertFalse(cycle.rolls)
        XCTAssertNil(cycle.next)
        cycle.advance()
        XCTAssertEqual(cycle.index, 0)
    }

    func testAPinAddedOrRemovedStartsAgainAtTheNewest() {
        var cycle = PinnedBarCycle()
        cycle.update(count: 3)
        cycle.advance(); cycle.advance()
        cycle.update(count: 3)
        XCTAssertEqual(cycle.index, 2, "the same number of pins keeps the place")
        cycle.update(count: 4)
        XCTAssertEqual(cycle.index, 0)
        cycle.advance()
        cycle.update(count: 2)
        XCTAssertEqual(cycle.index, 0)
        cycle.update(count: -1)
        XCTAssertEqual(cycle.count, 0)
        XCTAssertNil(cycle.next)
    }

    func testOrderIsNewestPinFirst() {
        XCTAssertEqual(PinnedBarCycle.order([10, 20, 30]), [30, 20, 10])
        XCTAssertEqual(PinnedBarCycle.order([]), [])
    }

    func testMoreCountsTheOthersUpTo99() {
        XCTAssertEqual(PinnedBarCycle.more(0), 0)
        XCTAssertEqual(PinnedBarCycle.more(1), 0)
        XCTAssertEqual(PinnedBarCycle.more(4), 3)
        XCTAssertEqual(PinnedBarCycle.more(250), 99)
    }

    func testShowsWhilePinnedUntilClosedAndAgainOnceThePinsChange() {
        XCTAssertFalse(PinnedBarCycle.shows([], dismissed: nil))
        XCTAssertTrue(PinnedBarCycle.shows([3, 1], dismissed: nil))
        XCTAssertFalse(PinnedBarCycle.shows([3, 1], dismissed: [3, 1]), "closed for these pins")
        XCTAssertTrue(PinnedBarCycle.shows([4, 3, 1], dismissed: [3, 1]), "a new pin brings it back")
        XCTAssertTrue(PinnedBarCycle.shows([1], dismissed: [3, 1]), "so does an unpin")
    }

    /// The carousel view keeps the same cycle: a roll it cannot animate (no height yet) still moves on, and a change in the
    /// number of pins starts again at the newest.
    func testCarouselViewRollsAndResets() {
        let view = PinnedBarCarouselView()
        let rows = (0..<3).map { AnyView(Text(verbatim: "pin \($0)")) }
        view.update(rows: rows, running: false)
        XCTAssertEqual(view.cycle.index, 0)
        view.roll()
        XCTAssertEqual(view.cycle.index, 1)
        view.roll()
        view.roll()
        XCTAssertEqual(view.cycle.index, 0)
        view.roll()
        view.update(rows: Array(rows.prefix(2)), running: false)
        XCTAssertEqual(view.cycle.index, 0)
        view.update(rows: Array(rows.prefix(1)), running: false)
        view.roll()
        XCTAssertEqual(view.cycle.index, 0, "one pin never rolls")
    }

    /// A click on the bar asks its handle which pin is on screen.
    func testHandleReadsThePinOnScreen() {
        let handle = PinnedBarCarouselHandle()
        XCTAssertEqual(handle.shownIndex, 0)
        let view = PinnedBarCarouselView()
        handle.view = view
        view.update(rows: (0..<2).map { AnyView(Text(verbatim: "\($0)")) }, running: false)
        view.roll()
        XCTAssertEqual(handle.shownIndex, 1)
    }
}
