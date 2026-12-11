import AppKit
import SwiftUI
import XCTest
@testable import CoreUI

@MainActor
final class NativeRowListTests: XCTestCase {
    // MARK: Which rows are drawn

    func testTheRowsShowingAreThoseTheStripTouches() {
        XCTAssertEqual(RowWindowing.visible(top: 0, bottom: 400, rowHeight: 40, count: 200), 0..<10)
        XCTAssertEqual(RowWindowing.visible(top: 410, bottom: 810, rowHeight: 40, count: 200), 10..<21)
        // Pulled past an end, as a trackpad lets the content be.
        XCTAssertEqual(RowWindowing.visible(top: -60, bottom: 340, rowHeight: 40, count: 200), 0..<9)
        XCTAssertEqual(RowWindowing.visible(top: 7900, bottom: 8300, rowHeight: 40, count: 200), 197..<200)
        XCTAssertEqual(RowWindowing.visible(top: 0, bottom: 400, rowHeight: 0, count: 200), 0..<0)
        XCTAssertEqual(RowWindowing.visible(top: 0, bottom: 400, rowHeight: 40, count: 0), 0..<0)
    }

    func testScrollingOverDrawnRowsChangesNothing() {
        let drawn = 0..<60
        for first in 0...40 {
            XCTAssertEqual(RowWindowing.scrolling(drawn: drawn, visible: first..<first + 10, count: 200), drawn, "at row \(first)")
        }
    }

    func testScrollingAddsACoupleOfRowsWhereTheyAreAboutToShow() {
        // Rows 49..<59 show, two beyond them must be drawn: two more are added past those.
        XCTAssertEqual(RowWindowing.scrolling(drawn: 0..<60, visible: 49..<59, count: 200), 0..<63)
        XCTAssertEqual(RowWindowing.scrolling(drawn: 40..<100, visible: 41..<51, count: 200), 37..<100)
        // Never past the list's own ends.
        XCTAssertEqual(RowWindowing.scrolling(drawn: 150..<198, visible: 189..<199, count: 200), 150..<200)
    }

    func testAJumpStartsAgainAroundWhatShows() {
        XCTAssertEqual(RowWindowing.scrolling(drawn: 0..<30, visible: 120..<130, count: 200), 116..<134)
        // The list got shorter than what was drawn.
        XCTAssertEqual(RowWindowing.scrolling(drawn: 100..<160, visible: 0..<5, count: 5), 0..<5)
    }

    func testALongScrollLetsGoOfTheRowsFarBehind() {
        // Ten rows show: sixty each way is the most kept.
        XCTAssertEqual(RowWindowing.scrolling(drawn: 0..<150, visible: 140..<150, count: 400), 80..<154)
    }

    func testAtRestTheRowsAroundAreAddedLotByLot() {
        let visible = 100..<110, count = 400
        var drawn = RowWindowing.scrolling(drawn: 0..<0, visible: visible, count: count)
        XCTAssertEqual(drawn, 96..<114)
        var lots = 0
        while true {
            let next = RowWindowing.resting(drawn: drawn, visible: visible, count: count)
            if next == drawn { break }
            XCTAssertLessThanOrEqual(next.count - drawn.count, RowWindowing.Reach.list.lot)
            XCTAssertTrue(next.lowerBound <= drawn.lowerBound && next.upperBound >= drawn.upperBound, "a lot only adds")
            drawn = next
            lots += 1
            XCTAssertLessThan(lots, 200)
        }
        XCTAssertEqual(drawn, RowWindowing.wanted(visible: visible, count: count))
        XCTAssertEqual(drawn, 40..<170)
    }

    func testAtRestWhatLiesBeyondIsLetGo() {
        XCTAssertEqual(RowWindowing.resting(drawn: 0..<200, visible: 100..<110, count: 400), 40..<170)
        // A short list is drawn whole.
        XCTAssertEqual(RowWindowing.resting(drawn: 0..<40, visible: 0..<10, count: 40), 0..<40)
    }

    // MARK: In a window

    private struct Item: Identifiable { let id: Int }

    private func host(_ view: some View) -> NSWindow {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 300, height: 400), styleMask: [.borderless], backing: .buffered, defer: false)
        window.contentView = NSHostingView(rootView: view.frame(width: 300, height: 400))
        settle(window)
        return window
    }

    private func settle(_ window: NSWindow, _ seconds: TimeInterval = 0.1) {
        for _ in 0..<3 {
            window.contentView?.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(seconds / 3))
        }
        window.contentView?.layoutSubtreeIfNeeded()
    }

    private func scrollView(in view: NSView?) -> NSScrollView? {
        guard let view else { return nil }
        if let found = view as? NSScrollView { return found }
        for child in view.subviews { if let found = scrollView(in: child) { return found } }
        return nil
    }

    func testTheContentIsAsTallAsAllItsRows() throws {
        let items = (0..<200).map(Item.init)
        let window = host(NativeRowList(items) { Text("row \($0.id)").frame(height: 40) })
        let scroll = try XCTUnwrap(scrollView(in: window.contentView))
        XCTAssertTrue(scroll.contentView is QuietClipView)
        XCTAssertEqual(scroll.frame.size, NSSize(width: 300, height: 400))
        XCTAssertEqual(scroll.documentView?.frame.size, NSSize(width: 300, height: 8000))
    }

    func testARevealedRowIsScrolledToJustFarEnough() throws {
        let items = (0..<200).map(Item.init)
        func list(_ reveal: Int?) -> AnyView {
            AnyView(NativeRowList(items, reveal: reveal) { Text("row \($0.id)").frame(height: 40) }.frame(width: 300, height: 400))
        }
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 300, height: 400), styleMask: [.borderless], backing: .buffered, defer: false)
        let root = NSHostingView(rootView: list(nil))
        window.contentView = root
        settle(window)
        let scroll = try XCTUnwrap(scrollView(in: root))
        func reveal(_ id: Int?) {
            root.rootView = list(id)
            settle(window)
        }
        reveal(5)
        XCTAssertEqual(scroll.contentView.bounds.minY, 0, "a row already showing moves nothing")
        reveal(150)
        XCTAssertEqual(scroll.contentView.bounds.maxY, 151 * 40, "a row below comes to the bottom")
        reveal(100)
        XCTAssertEqual(scroll.contentView.bounds.minY, 100 * 40, "a row above comes to the top")
    }

    func testAScrollAsksSwiftUIForNothing() throws {
        let items = (0..<200).map(Item.init)
        let window = host(NativeRowList(items) { Text("row \($0.id)").frame(height: 40) })
        let scroll = try XCTUnwrap(scrollView(in: window.contentView))
        let clip = try XCTUnwrap(scroll.contentView as? QuietClipView)
        let document = try XCTUnwrap(scroll.documentView)
        // The rows around those showing are drawn once the list has been at rest: let that finish.
        settle(window, 1.5)
        XCTAssertFalse(document.needsLayout)
        var movingInside = false
        let token = NotificationCenter.default.addObserver(forName: NSView.boundsDidChangeNotification, object: clip, queue: nil) { _ in
            MainActor.assumeIsolated { movingInside = clip.isMoving }
        }
        defer { NotificationCenter.default.removeObserver(token) }
        clip.postsBoundsChangedNotifications = true
        for y in stride(from: 20, through: 400, by: 20) {
            clip.scroll(to: NSPoint(x: 0, y: CGFloat(y)))
            XCTAssertFalse(document.needsLayout, "at \(y)")
            XCTAssertFalse(document.needsUpdateConstraints, "at \(y)")
        }
        XCTAssertTrue(movingInside)
        XCTAssertFalse(clip.isMoving)
        XCTAssertEqual(clip.bounds.minY, 400)
    }

    /// AppKit's own answer to "may this scroll view be scrolled off the main thread?" (not public: skipped if it goes).
    private func scrollsOffTheMainThread(_ scroll: NSScrollView) throws -> Bool {
        let selector = NSSelectorFromString("_isConcurrentScrollingCompatible")
        guard scroll.responds(to: selector) else { throw XCTSkip("AppKit no longer answers this") }
        typealias Answer = @convention(c) (AnyObject, Selector) -> Bool
        return unsafeBitCast(scroll.method(for: selector), to: Answer.self)(scroll, selector)
    }

    func testTheListMayBeScrolledOffTheMainThread() throws {
        let items = (0..<200).map(Item.init)
        let window = host(NativeRowList(items) { Text("row \($0.id)").frame(height: 40) })
        XCTAssertTrue(try scrollsOffTheMainThread(try XCTUnwrap(scrollView(in: window.contentView))))
        // What the list is spared: a hosting view as it comes keeps its scroll view on the main thread.
        let plain = NSScrollView(frame: NSRect(x: 0, y: 0, width: 300, height: 400))
        plain.documentView = NSHostingView(rootView: Color.red.frame(height: 2000))
        XCTAssertFalse(try scrollsOffTheMainThread(plain))
    }

    func testWhatIsReadyToScrollOverIsTheRowsDrawn() throws {
        let items = (0..<200).map(Item.init)
        let window = host(NativeRowList(items) { Text("row \($0.id)").frame(height: 40) })
        let document = try XCTUnwrap(scrollView(in: window.contentView)?.documentView)
        settle(window, 1.5)
        // Ten rows show, sixty more below are drawn at rest: AppKit may scroll over those seventy on its own.
        document.prepareContent(in: document.visibleRect)
        XCTAssertEqual(document.preparedContentRect, NSRect(x: 0, y: 0, width: 300, height: 70 * 40))
    }

    func testAllOfAContentDrawnWholeIsReady() {
        let document = QuietHostingView(rootView: Color.red.frame(height: 2000))
        document.frame = NSRect(x: 0, y: 0, width: 300, height: 2000)
        document.prepareContent(in: NSRect(x: 0, y: 0, width: 300, height: 400))
        XCTAssertEqual(document.preparedContentRect, document.bounds)
    }

    func testOutsideAScrollTheContentStillAsksForItsLayout() throws {
        let scroll = NSScrollView(frame: NSRect(x: 0, y: 0, width: 300, height: 400))
        let clip = QuietClipView()
        scroll.contentView = clip
        let document = QuietHostingView(rootView: Color.red.frame(height: 2000))
        document.frame = NSRect(x: 0, y: 0, width: 300, height: 2000)
        scroll.documentView = document
        let window = NSWindow(contentRect: scroll.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.contentView = scroll
        settle(window)
        XCTAssertFalse(document.needsLayout)
        document.needsLayout = true
        XCTAssertTrue(document.needsLayout)
        XCTAssertEqual(document.safeAreaInsets.top, 0)
    }
}
