import AppKit
import SwiftUI
import XCTest
@testable import CoreUI

@MainActor
final class NativeScrollTests: XCTestCase {
    // MARK: Rows counted from the start

    func testRowsAreCountedFromTheStartOfTheContentToo() {
        let heights = RowHeights()
        heights.setInsets(top: 8, bottom: 16)
        heights.setRows(["a", "b", "c"])
        for (id, height) in [("a", 30), ("b", 50), ("c", 20)] { heights.measure(id, height: CGFloat(height)) }
        XCTAssertEqual(heights.above(0), 8)
        XCTAssertEqual(heights.above(1), 38)
        XCTAssertEqual(heights.above(2), 88)
        XCTAssertEqual(heights.height(0), 30)
        // A row measured under another does not move it.
        heights.measure("c", height: 90)
        XCTAssertEqual(heights.above(1), 38)
        XCTAssertEqual(heights.rows(fromStart: 0, to: 30), 0..<1)
        XCTAssertEqual(heights.rows(fromStart: 40, to: 100), 1..<3)
        XCTAssertEqual(heights.rows(fromStart: -50, to: 10), 0..<1)
        XCTAssertTrue(heights.rows(fromStart: 300, to: 400).isEmpty)
    }

    func testRowsNotMeasuredMayFollowTheAverageOfThoseMeasured() {
        let heights = RowHeights()
        heights.guessFollows = true
        heights.setRows(["a", "b", "c", "d"])
        XCTAssertEqual(heights.total, 4 * RowHeights.firstGuess)
        heights.measure("a", height: 40)
        XCTAssertEqual(heights.total, 160)
        heights.measure("b", height: 60)
        XCTAssertEqual(heights.total, 200)
        XCTAssertEqual(heights.above(3), 150)
        heights.measure("d", height: 10)
        XCTAssertEqual(heights.height(2), 110.0 / 3, accuracy: 0.01)
        XCTAssertEqual(heights.height(3), 10)
    }

    // MARK: The list

    private final class Seen {
        var appeared: Set<Int> = []
        var pressed: [Int] = []
        var footers = 0
    }

    @MainActor private final class Rig {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 300, height: 400), styleMask: [.borderless], backing: .buffered, defer: false)
        let seen = Seen()
        private let hosting = NSHostingView(rootView: AnyView(EmptyView()))

        init() {
            window.contentView = hosting
            window.orderBack(nil)
        }

        deinit { MainActor.assumeIsolated { window.orderOut(nil) } }

        func show(_ view: some View) { hosting.rootView = AnyView(view.frame(width: 300, height: 400)) }

        /// Rows `ids`, each `height(id)` tall, with a foot under them that counts its appearances when `foot` is set.
        func show(rows ids: Range<Int>, spacing: CGFloat = 0, insets: EdgeInsets = EdgeInsets(), foot: Bool = false,
                  height: @escaping (Int) -> CGFloat = { _ in 50 }) {
            show(NativeScroll(spacing: spacing, insets: insets) { [seen] in
                ForEach(Array(ids), id: \.self) { id in
                    Button { seen.pressed.append(id) } label: { Color.red.frame(maxWidth: .infinity).frame(height: height(id)) }
                        .buttonStyle(.plain)
                        .onAppear { seen.appeared.insert(id) }
                }
                if foot { Color.blue.frame(height: 20).onAppear { seen.footers += 1 } }
            })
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
        var contentHeight: CGFloat { scroll.documentView?.frame.height ?? -1 }

        /// Scrolls as a hand does: by moving the clip view.
        func scroll(toOrigin y: CGFloat) {
            scroll.contentView.scroll(to: NSPoint(x: 0, y: y))
            scroll.reflectScrolledClipView(scroll.contentView)
        }

        /// A click `fromTop` under the top of the room, as the mouse makes one; the row it pressed.
        func press(_ fromTop: CGFloat) -> Int? {
            let before = seen.pressed.count
            for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                window.sendEvent(NSEvent.mouseEvent(with: type, location: NSPoint(x: 150, y: 400 - fromTop), modifierFlags: [],
                                                    timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                                                    context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!)
            }
            RunLoop.main.run(until: Date().addingTimeInterval(0.1))
            return seen.pressed.count > before ? seen.pressed.last : nil
        }
    }

    func testOnlyTheRowsNearWhatShowsAreDrawn() {
        let rig = Rig()
        rig.show(rows: 0..<400)
        rig.settle()
        XCTAssertEqual(rig.origin, 0)
        XCTAssertTrue(rig.seen.appeared.contains(0))
        XCTAssertTrue(rig.seen.appeared.contains(7), "the eight rows of 50 pt that show in 400 pt")
        XCTAssertLessThan(rig.seen.appeared.count, 60, "three screens each way, not all 400")
        XCTAssertFalse(rig.seen.appeared.contains(399))
        XCTAssertEqual(rig.contentHeight, 20000, "the rows not drawn count for the height of those measured")
    }

    func testSpacingAndInsetsAreAStackSAndItsPadding() {
        let rig = Rig()
        rig.show(rows: 0..<10, spacing: 8, insets: EdgeInsets(top: 10, leading: 20, bottom: 12, trailing: 20))
        rig.settle()
        let whole: CGFloat = 594
        XCTAssertEqual(rig.contentHeight, whole, "10 pt above, ten rows of 50 pt, nine gaps of 8 pt, 12 pt under")
        XCTAssertEqual(rig.press(5), nil, "the room above the first row")
        XCTAssertEqual(rig.press(15), 0)
        XCTAssertEqual(rig.press(64), nil, "between the first row and the second")
        XCTAssertEqual(rig.press(70), 1)
    }

    func testAClickPressesTheRowUnderItWhereverTheListIs() {
        let rig = Rig()
        rig.show(rows: 0..<400)
        rig.settle()
        XCTAssertEqual(rig.press(25), 0)
        XCTAssertEqual(rig.press(375), 7)
        rig.scroll(toOrigin: 1000)
        rig.settle()
        XCTAssertEqual(rig.press(25), 20)
        XCTAssertTrue(rig.seen.appeared.contains(27))
    }

    func testAViewAtTheEndAppearsOnlyWhenTheListGetsThere() {
        let rig = Rig()
        rig.show(rows: 0..<400, foot: true)
        rig.settle()
        XCTAssertEqual(rig.seen.footers, 0, "what loads more on appearing must not load everything at once")
        rig.scroll(toOrigin: 19620)
        rig.settle()
        XCTAssertEqual(rig.seen.footers, 1)
        XCTAssertEqual(rig.press(395), nil, "the foot shows under the last row")
        XCTAssertEqual(rig.press(370), 399)
    }

    func testAViewAtTheEndOfAShortListWaitsToBeScrolledToAsWell() {
        let rig = Rig()
        // Twelve rows are few enough to be drawn at once; eight of them show.
        rig.show(rows: 0..<12, foot: true)
        rig.settle()
        XCTAssertTrue(rig.seen.appeared.contains(11))
        XCTAssertEqual(rig.seen.footers, 0)
        rig.scroll(toOrigin: 220)
        rig.settle()
        XCTAssertEqual(rig.seen.footers, 1)
        XCTAssertEqual(rig.contentHeight, 620)
    }

    func testAViewAtTheEndOfRowsThatAllShowIsDrawnWithThem() {
        let rig = Rig()
        rig.show(rows: 0..<3, foot: true)
        rig.settle()
        XCTAssertEqual(rig.seen.footers, 1)
        XCTAssertEqual(rig.contentHeight, 170)
    }

    func testRowsMeasuredAboveLeaveTheListOnWhatItShows() {
        let rig = Rig()
        // Before any is drawn a row counts for a guess; these are shorter and taller than it by turns.
        rig.show(rows: 0..<400) { $0 % 2 == 0 ? 30 : 70 }
        rig.settle(0.2)
        // A jump, as the scroller's knob makes one: the rows above were never drawn.
        rig.scroll(toOrigin: 6000)
        rig.settle(0.05)
        let shown = rig.press(100)
        XCTAssertNotNil(shown)
        // At rest the rows around are drawn, those above too, and turn out other heights than they counted for.
        rig.settle(1.5)
        XCTAssertEqual(rig.press(100), shown)
        XCTAssertNotEqual(rig.origin, 6000, "the list moved with the rows it shows")
    }

    /// A swipe that goes on past an end pulls the list past it, and AppKit lets it back by itself. Put back at the end
    /// after each layout instead (one a frame while it scrolls), the page jumped there and out again: it flickered.
    func testAListPulledPastAnEndIsLeftThere() {
        let rig = Rig()
        rig.show(rows: 0..<40)
        rig.settle()
        XCTAssertEqual(rig.contentHeight, 2000)
        rig.scroll(toOrigin: -30)
        rig.settle(0.4)
        XCTAssertEqual(rig.origin, -30, "past its start")
        rig.scroll(toOrigin: 1640)
        rig.settle(0.4)
        XCTAssertEqual(rig.origin, 1640, "past its end")
    }

    func testAListThatGetsShorterIsPutAtItsNewEnd() {
        let rig = Rig()
        rig.show(rows: 0..<40)
        rig.settle()
        rig.scroll(toOrigin: 1600)
        rig.settle(0.4)
        rig.show(rows: 0..<20)
        rig.settle()
        XCTAssertEqual(rig.contentHeight, 1000)
        XCTAssertEqual(rig.origin, 600)
    }

    func testRowsAddedAtTheStartShowWhenTheListIsThere() {
        let rig = Rig()
        rig.show(rows: 0..<50)
        rig.settle()
        rig.show(rows: -3..<50)
        rig.settle()
        XCTAssertEqual(rig.origin, 0)
        XCTAssertEqual(rig.press(25), -3)
        XCTAssertEqual(rig.contentHeight, 2650)
    }

    func testAPageInOneStackIsDrawnWhole() {
        let rig = Rig()
        let seen = rig.seen
        rig.show(NativeScroll {
            VStack(spacing: 0) {
                ForEach(0..<40, id: \.self) { id in Color.red.frame(height: 50).onAppear { seen.appeared.insert(id) } }
            }
        })
        rig.settle()
        XCTAssertEqual(seen.appeared.count, 40)
        XCTAssertEqual(rig.contentHeight, 2000)
    }

    func testContentShorterThanTheRoomSitsAtItsTop() {
        let rig = Rig()
        rig.show(rows: 0..<3)
        rig.settle()
        XCTAssertEqual(rig.contentHeight, 150)
        XCTAssertEqual(rig.press(125), 2)
        XCTAssertEqual(rig.press(200), nil)
    }

    func testTheListMayBeScrolledOffTheMainThread() throws {
        let rig = Rig()
        rig.show(rows: 0..<200)
        rig.settle(0.2)
        let selector = NSSelectorFromString("_isConcurrentScrollingCompatible")
        guard rig.scroll.responds(to: selector) else { throw XCTSkip("AppKit no longer answers this") }
        typealias Answer = @convention(c) (AnyObject, Selector) -> Bool
        XCTAssertTrue(unsafeBitCast(rig.scroll.method(for: selector), to: Answer.self)(rig.scroll, selector))
    }
}
