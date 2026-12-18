import AppKit
import SwiftUI
import XCTest
@testable import CoreUI

@MainActor
final class BottomRowListTests: XCTestCase {
    // MARK: How tall the rows are

    func testRowsAreCountedFromTheEndOfTheContent() {
        let heights = RowHeights()
        heights.setInsets(top: 8, bottom: 16)
        heights.setRows(["a", "b", "c"])
        for (id, height) in [("a", 30), ("b", 50), ("c", 20)] { heights.measure(id, height: CGFloat(height)) }
        XCTAssertEqual(heights.below(2), 16)
        XCTAssertEqual(heights.below(1), 36)
        XCTAssertEqual(heights.below(0), 86)
        XCTAssertEqual(heights.total, 124)
    }

    func testARowNotDrawnYetCountsForTheAverageOfThoseMeasured() {
        let heights = RowHeights()
        heights.setRows(["a", "b"])
        XCTAssertEqual(heights.total, 2 * RowHeights.firstGuess)
        heights.measure("a", height: 40)
        heights.measure("b", height: 60)
        heights.setRows(["new", "a", "b"])
        XCTAssertEqual(heights.height(0), 50)
        // The guess a row joined with stays until the row is drawn: the rows under it do not shift as the average does.
        heights.measure("b", height: 160)
        heights.setRows(["newer", "new", "a", "b"])
        XCTAssertEqual(heights.height(1), 50)
        XCTAssertEqual(heights.height(0), 100)
    }

    func testRowsAddedOrMeasuredAboveMoveNoRowUnderThem() {
        let heights = RowHeights()
        heights.setRows(["a", "b", "c"])
        for id in ["a", "b", "c"] { heights.measure(id, height: 40) }
        let before = heights.below(0)
        heights.setRows(["x", "y", "a", "b", "c"])
        XCTAssertEqual(heights.below(2), before)
        heights.measure("x", height: 300)
        XCTAssertEqual(heights.below(2), before)
        // A row that grows under another does move it.
        heights.measure("c", height: 90)
        XCTAssertEqual(heights.below(2), before + 50)
    }

    func testTheRowsOfAStripAreThoseItTouches() {
        let heights = RowHeights()
        heights.setRows((0..<10).map { AnyHashable($0) })
        for id in 0..<10 { heights.measure(AnyHashable(id), height: 100) }
        // Row 9 lies from 0 to 100 above the end, row 0 from 900 to 1000.
        XCTAssertEqual(heights.rows(from: 0, to: 250), 7..<10)
        XCTAssertEqual(heights.rows(from: 100, to: 300), 7..<9)
        XCTAssertEqual(heights.rows(from: 950, to: 1400), 0..<1)
        XCTAssertEqual(heights.rows(from: -200, to: 50), 9..<10)
        XCTAssertTrue(heights.rows(from: 1000, to: 1200).isEmpty)
        XCTAssertTrue(heights.rows(from: 300, to: 300).isEmpty)
    }

    // MARK: Which rows are drawn

    func testAScrollKeepsAScreenOfRowsDrawnAheadOnTheSideItMovesTo() {
        let reach = RowWindowing.Reach.tall
        // Ten rows show; moving toward the first rows, ten more are wanted above them.
        let up = RowWindowing.scrolling(drawn: 95..<112, visible: 100..<110, count: 400, reach: reach, toward: -1)
        XCTAssertEqual(up, 88..<112)
        let down = RowWindowing.scrolling(drawn: 98..<115, visible: 100..<110, count: 400, reach: reach, toward: 1)
        XCTAssertEqual(down, 98..<122)
        // With a screen drawn ahead, a move adds nothing.
        XCTAssertEqual(RowWindowing.scrolling(drawn: 90..<112, visible: 100..<110, count: 400, reach: reach, toward: -1), 90..<112)
    }

    func testTheHostingViewKeepsItsHeightWhileTheContentChangesByALittle() {
        let step = PileContent.hostStep
        XCTAssertEqual(PileContent.hostHeight(for: 100, now: 0), step)
        XCTAssertEqual(PileContent.hostHeight(for: step + 10, now: step), 2 * step)
        // Rows measured shorter, then taller: nothing to lay out again.
        XCTAssertEqual(PileContent.hostHeight(for: step + 900, now: 2 * step), 2 * step)
        XCTAssertEqual(PileContent.hostHeight(for: 2 * step - 1, now: 2 * step), 2 * step)
        // A chat replaced by a much shorter one gives the room back.
        XCTAssertEqual(PileContent.hostHeight(for: 500, now: 6 * step), step)
    }

    // MARK: The trackpad's distance

    func testABoostedSwipeScrollsTwiceAsFarUpAndDownOnly() throws {
        let cg = try XCTUnwrap(CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 2, wheel1: -10, wheel2: 4, wheel3: 0))
        cg.setIntegerValueField(.scrollWheelEventIsContinuous, value: 1)
        cg.setIntegerValueField(.scrollWheelEventScrollPhase, value: 2)
        let event = try XCTUnwrap(NSEvent(cgEvent: cg))
        XCTAssertEqual(event.scrollingDeltaY, -10)
        let boosted = TrackpadScrollBoost.boosted(event, by: 2)
        XCTAssertEqual(boosted.scrollingDeltaY, -20)
        XCTAssertEqual(boosted.scrollingDeltaX, event.scrollingDeltaX, "sideways belongs to what lies under the list")
        XCTAssertEqual(event.scrollingDeltaX, 4)
        XCTAssertEqual(boosted.phase, event.phase)
        XCTAssertTrue(boosted.hasPreciseScrollingDeltas)
        XCTAssertTrue(TrackpadScrollBoost.boosted(event, by: 1) === event)
    }

    /// Fails on a macOS whose AppKit reads the trackpad some other way: the lists then scroll at the system's speed.
    func testTheSwipesAppKitReadsOffTheMainThreadAreScaledToo() {
        XCTAssertTrue(TrackpadScrollBoost.isReady)
    }

    // MARK: The list

    private struct Item: Identifiable, Equatable {
        let id: Int
        var height: CGFloat = 50
    }

    private final class Seen {
        var showing: Set<Int> = []
        var end = false
        var geometry = BottomRowGeometry()
        var hands = 0
        var pressed: [Int] = []
        /// From the lower edge of what shows to the end of the content.
        var below: CGFloat { geometry.content - geometry.container - geometry.offset }
    }

    @MainActor private final class Rig {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 300, height: 400), styleMask: [.borderless], backing: .buffered, defer: false)
        let controller = BottomRowController()
        let seen = Seen()
        private let hosting = NSHostingView(rootView: AnyView(EmptyView()))

        init() { window.contentView = hosting }

        func show(_ items: [Item]) {
            var events = BottomRowEvents()
            events.showing = { [seen] rows, end in seen.showing = Set(rows.compactMap { $0.base as? Int }); seen.end = end }
            events.geometry = { [seen] in seen.geometry = $0 }
            events.hand = { [seen] in seen.hands += 1 }
            hosting.rootView = AnyView(BottomRowList(items, controller: controller, events: events, topInset: 10, bottomInset: 10) { [seen] item in
                Button { seen.pressed.append(item.id) } label: { Color.red.frame(maxWidth: .infinity).frame(height: item.height) }.buttonStyle(.plain)
            }.frame(width: 300, height: 400))
        }

        /// A click at `point` of the window (from its lower left corner), as the mouse makes one.
        func click(at point: NSPoint) {
            for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                window.sendEvent(NSEvent.mouseEvent(with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                                                    windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!)
            }
            RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        }

        /// Lays out and lets the list come to rest: its rows around are drawn a moment after it stops.
        func settle(_ seconds: TimeInterval = 0.6) {
            let end = Date().addingTimeInterval(seconds)
            while Date() < end {
                window.contentView?.layoutSubtreeIfNeeded()
                RunLoop.main.run(until: Date().addingTimeInterval(0.02))
            }
            window.contentView?.layoutSubtreeIfNeeded()
        }

        var scroll: NSScrollView {
            func find(_ view: NSView?) -> NSScrollView? {
                guard let view else { return nil }
                if let found = view as? NSScrollView { return found }
                for child in view.subviews { if let found = find(child) { return found } }
                return nil
            }
            return find(window.contentView)!
        }

        var origin: CGFloat { scroll.contentView.bounds.origin.y }

        /// Scrolls as a hand does: by moving the clip view.
        func scroll(toOrigin y: CGFloat) {
            scroll.contentView.scroll(to: NSPoint(x: 0, y: y))
            scroll.reflectScrolledClipView(scroll.contentView)
        }
    }

    private func rows(_ ids: Range<Int>) -> [Item] { ids.map { Item(id: $0) } }

    func testTheListOpensAtItsEnd() {
        let rig = Rig()
        rig.show(rows(0..<200))
        rig.settle()
        XCTAssertEqual(rig.origin, 0)
        XCTAssertTrue(rig.seen.end)
        XCTAssertEqual(rig.seen.showing.max(), 199)
        XCTAssertEqual(rig.seen.showing.count, 8, "400 pt of room over 10 pt and rows of 50")
        XCTAssertEqual(rig.seen.below, 0, accuracy: 0.5)
        XCTAssertEqual(rig.seen.geometry.container, 400)
    }

    func testAtItsEndTheListFollowsRowsComingInAndRowsGrowing() {
        let rig = Rig()
        rig.show(rows(0..<200))
        rig.settle()
        rig.show(rows(0..<201))
        rig.settle(0.2)
        XCTAssertEqual(rig.origin, 0)
        XCTAssertTrue(rig.seen.showing.contains(200))
        var grown = rows(0..<201)
        grown[200].height = 220
        rig.show(grown)
        rig.settle(0.2)
        XCTAssertEqual(rig.origin, 0)
        XCTAssertTrue(rig.seen.end)
        XCTAssertEqual(rig.seen.showing.max(), 200)
        XCTAssertEqual(rig.seen.showing.count, 5, "the row of 220 and what is left of the room")
    }

    func testAtItsEndTheRowsThatShowSlideUpForARowComingInInsteadOfJumping() {
        let rig = Rig()
        rig.window.contentView?.wantsLayer = true
        rig.show(rows(0..<200))
        rig.settle()
        XCTAssertNil(rig.controller.scroller?.lastSlide, "a list that opens does not slide")
        rig.show(rows(0..<201))
        rig.settle(0.05)
        // The list is already at its end; the rows are moved from where they showed, by the new row's 50 pt.
        XCTAssertEqual(rig.origin, 0)
        XCTAssertEqual(rig.controller.scroller?.lastSlide, 50)
        // Scrolled away, a row coming in moves nothing.
        rig.settle()
        rig.scroll(toOrigin: 600)
        rig.settle()
        rig.show(rows(0..<202))
        rig.settle(0.05)
        XCTAssertEqual(rig.controller.scroller?.lastSlide, 50)
        XCTAssertEqual(rig.origin, 650, accuracy: 0.5)
    }

    func testScrolledAwayTheListStaysOnTheRowsItShows() {
        let rig = Rig()
        rig.show(rows(0..<200))
        rig.settle()
        rig.scroll(toOrigin: 1000)
        rig.settle()
        let showing = rig.seen.showing
        XCTAssertEqual(showing.max(), 180)
        XCTAssertFalse(rig.seen.end)
        // Older rows above: nothing moves.
        rig.show(rows(-50..<200))
        rig.settle()
        XCTAssertEqual(rig.seen.showing, showing)
        XCTAssertEqual(rig.origin, 1000)
        // A row coming in under them, and one growing there: the list moves with what it shows.
        var more = rows(-50..<201)
        rig.show(more)
        rig.settle()
        XCTAssertEqual(rig.seen.showing, showing)
        XCTAssertEqual(rig.origin, 1050)
        more[more.count - 1].height = 130
        rig.show(more)
        rig.settle()
        XCTAssertEqual(rig.seen.showing, showing)
        XCTAssertEqual(rig.origin, 1130)
    }

    /// At its very top a chat shows its "loading" row and the day line of its oldest messages; older rows come in under
    /// both, and the day line goes up to where that day now starts. The list stays on the messages it showed: it used to
    /// keep the topmost of those rows in place instead, so the page just loaded pushed the reader's messages down.
    func testAtItsTopOlderRowsComingInUnderRowsThatMoveLeaveTheReaderWhereTheyWere() {
        let rig = Rig()
        let header = Item(id: -1_000, height: 30), day = Item(id: -2_000, height: 40)
        rig.show([header, day] + rows(0..<20))
        rig.settle()
        // 30 + 40 + 20 rows of 50 + 10 pt at each end, in 400 pt of room: at the top.
        rig.scroll(toOrigin: 690)
        rig.settle()
        XCTAssertTrue(rig.seen.showing.isSuperset(of: [-1_000, -2_000, 0]))
        let messages = rig.seen.showing.filter { $0 >= 0 }
        rig.show([header, day] + rows(-20..<20))
        rig.settle()
        XCTAssertEqual(rig.origin, 690, "the messages that showed stay where they were")
        XCTAssertTrue(messages.isSubset(of: rig.seen.showing))
        XCTAssertTrue(rig.seen.showing.isDisjoint(with: [-1_000, -2_000]), "both went up with the start of the list")
    }

    /// Rows growing under what shows still move it all alike, the day line too: the list follows them.
    func testRowsGrowingUnderTheRowsThatShowMoveThemAll() {
        let rig = Rig()
        let day = Item(id: -2_000, height: 40)
        var items = rows(0..<10) + [day] + rows(10..<30)
        rig.show(items)
        rig.settle()
        rig.scroll(toOrigin: 700)
        rig.settle()
        let showing = rig.seen.showing
        XCTAssertTrue(showing.contains(-2_000))
        items[items.count - 1].height = 150
        rig.show(items)
        rig.settle()
        XCTAssertEqual(rig.origin, 800)
        XCTAssertEqual(rig.seen.showing, showing)
    }

    /// Pulled past its first rows by a swipe that goes on, the list is AppKit's to bring back: a layout leaves it there.
    func testAListPulledPastItsFirstRowsIsLeftThere() {
        let rig = Rig()
        // 20 rows of 50 and 10 pt at each end, in 400 pt of room.
        rig.show(rows(0..<20))
        rig.settle()
        rig.scroll(toOrigin: 620)
        rig.settle()
        XCTAssertEqual(rig.scroll.documentView?.frame.height, 1020, "every row measured")
        rig.scroll(toOrigin: 650)
        rig.settle(0.4)
        XCTAssertEqual(rig.origin, 650)
        // Shorter than where it is: at its first rows.
        rig.show(rows(10..<20))
        rig.settle()
        XCTAssertEqual(rig.origin, 120)
    }

    func testTheListGoesToARowAndBackToItsEnd() {
        let rig = Rig()
        rig.show(rows(0..<400))
        rig.settle()
        rig.controller.scroll(to: AnyHashable(40), anchor: 0)
        rig.settle(1.2)
        XCTAssertEqual(rig.seen.showing.min(), 40, "its top at the top of the room")
        rig.controller.scroll(to: AnyHashable(300), anchor: 0.5)
        rig.settle(1.2)
        let showing = rig.seen.showing.sorted()
        XCTAssertEqual(showing[showing.count / 2], 300, "in the middle of the room")
        rig.controller.scrollToEnd()
        rig.settle(0.2)
        XCTAssertEqual(rig.origin, 0)
        XCTAssertTrue(rig.seen.end)
    }

    func testAGlideToARowNearbyEndsOnIt() {
        let rig = Rig()
        rig.show(rows(0..<200))
        rig.window.orderBack(nil)
        defer { rig.window.orderOut(nil) }
        rig.settle()
        // Row 190 is drawn already: the list glides there.
        rig.controller.scroll(to: AnyHashable(190), anchor: 0, over: 0.2)
        rig.settle(1.2)
        XCTAssertEqual(rig.seen.showing.min(), 190)
        XCTAssertEqual(rig.origin, 110, "nine rows of 50 and the 10 pt under them, less the room's 400 pt, from the row's top at 510")
        rig.controller.scrollToEnd(over: 0.2)
        rig.settle(0.8)
        XCTAssertEqual(rig.origin, 0)
        XCTAssertTrue(rig.seen.end)
    }

    func testAClickPressesTheRowUnderIt() {
        let rig = Rig()
        rig.show(rows(0..<200))
        rig.window.orderBack(nil)
        defer { rig.window.orderOut(nil) }
        rig.settle()
        // 35 pt above the room's lower edge: past the 10 pt of room under the rows, in the last row.
        rig.click(at: NSPoint(x: 150, y: 35))
        XCTAssertEqual(rig.seen.pressed, [199])
        rig.click(at: NSPoint(x: 150, y: 385))
        XCTAssertEqual(rig.seen.pressed, [199, 192])
        // Scrolled 1000 pt from the end, the row there is twenty rows of 50 pt up.
        rig.scroll(toOrigin: 1000)
        rig.settle()
        rig.click(at: NSPoint(x: 150, y: 35))
        XCTAssertEqual(rig.seen.pressed, [199, 192, 179])
    }

    func testAShortListSitsAtTheBottomOfItsRoom() {
        let rig = Rig()
        rig.show(rows(0..<3))
        rig.settle()
        XCTAssertEqual(rig.origin, 0)
        XCTAssertEqual(rig.seen.showing, [0, 1, 2])
        XCTAssertTrue(rig.seen.end)
        XCTAssertEqual(rig.seen.geometry.content, 170)
        XCTAssertEqual(rig.seen.geometry.offset, -230, "the content ends where the room does, so it starts below the room's top")
    }

    func testTheListMayBeScrolledOffTheMainThread() throws {
        let rig = Rig()
        rig.show(rows(0..<200))
        rig.settle(0.2)
        let selector = NSSelectorFromString("_isConcurrentScrollingCompatible")
        guard rig.scroll.responds(to: selector) else { throw XCTSkip("AppKit no longer answers this") }
        typealias Answer = @convention(c) (AnyObject, Selector) -> Bool
        XCTAssertTrue(unsafeBitCast(rig.scroll.method(for: selector), to: Answer.self)(rig.scroll, selector))
    }
}
