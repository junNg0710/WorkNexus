import AppKit
import SwiftUI
import XCTest
@testable import CoreUI

/// A `NativeScroll` inside other things that take the pointer: a board scrolled sideways under its columns, a column
/// that takes what is dropped on its cards.
@MainActor
final class NativeScrollNestingTests: XCTestCase {
    private final class Seen {
        var dropped: [String] = []
    }

    @MainActor private final class Rig {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 300, height: 400), styleMask: [.borderless], backing: .buffered, defer: false)
        let seen = Seen()

        init(_ view: some View) {
            window.contentView = NSHostingView(rootView: AnyView(view.frame(width: 300, height: 400)))
            window.orderBack(nil)
            settle()
        }

        deinit { MainActor.assumeIsolated { window.orderOut(nil) } }

        func settle(_ seconds: TimeInterval = 0.5) {
            let end = Date().addingTimeInterval(seconds)
            while Date() < end {
                window.contentView?.layoutSubtreeIfNeeded()
                RunLoop.main.run(until: Date().addingTimeInterval(0.02))
            }
        }

        /// Every scroll view in the window, the outer ones first.
        var scrolls: [NSScrollView] {
            var found: [NSScrollView] = []
            func walk(_ view: NSView) {
                if let scroll = view as? NSScrollView { found.append(scroll) }
                view.subviews.forEach(walk)
            }
            window.contentView.map(walk)
            return found
        }

        /// The view AppKit hands a drag at `point` to: the frontmost one there that takes drags.
        func dragTarget(at point: NSPoint) -> NSView? {
            var target: NSView?
            func walk(_ view: NSView) {
                if !view.registeredDraggedTypes.isEmpty, !view.isHiddenOrHasHiddenAncestor, view.convert(view.bounds, to: nil).contains(point) { target = view }
                view.subviews.forEach(walk)
            }
            window.contentView.map(walk)
            return target
        }
    }

    private func rows() -> some View {
        ForEach(0..<60, id: \.self) { _ in Color.red.frame(height: 50) }
    }

    /// A turn of a wheel: `across` points sideways, `along` up or down.
    private func wheel(across: Int32, along: Int32) throws -> NSEvent {
        let cg = try XCTUnwrap(CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 2, wheel1: along, wheel2: across, wheel3: 0))
        return try XCTUnwrap(NSEvent(cgEvent: cg))
    }

    /// What stands in for the board: a scroll view that notes the scrolls handed on to it.
    private final class Board: NSScrollView {
        var taken: [NSEvent] = []
        override func scrollWheel(with event: NSEvent) { taken.append(event) }
    }

    /// A list in a board twice its width; the board, and the list.
    private func board() throws -> (Rig, Board, NSScrollView) {
        let rig = Rig(Color.clear)
        let board = Board(frame: NSRect(x: 0, y: 0, width: 300, height: 400))
        let content = NSHostingView(rootView: NativeScroll { self.rows() }.frame(width: 300, height: 400).frame(width: 600, alignment: .leading))
        content.frame = NSRect(x: 0, y: 0, width: 600, height: 400)
        board.documentView = content
        rig.window.contentView = board
        rig.settle()
        return (rig, board, try XCTUnwrap(rig.scrolls.first { $0 is BoostedScrollView }))
    }

    func testATurnOfTheWheelSidewaysOverAListGoesToWhatLiesUnderIt() throws {
        let (rig, board, list) = try board()
        list.scrollWheel(with: try wheel(across: -30, along: 0))
        XCTAssertEqual(board.taken.count, 1, "the list cannot scroll sideways: the board's to take")
        list.scrollWheel(with: try wheel(across: 0, along: -30))
        XCTAssertEqual(board.taken.count, 1, "up and down is the list's")
        _ = rig
    }

    func testASwipeSidewaysOverAListGoesToWhatLiesUnderIt() throws {
        let (rig, board, list) = try board()
        for phase in [Int64(1), 2, 2, 4] {
            let event = try wheel(across: -12, along: -2)
            let cg = try XCTUnwrap(event.cgEvent)
            cg.setIntegerValueField(.scrollWheelEventIsContinuous, value: 1)
            cg.setIntegerValueField(.scrollWheelEventScrollPhase, value: phase)
            list.scrollWheel(with: try XCTUnwrap(NSEvent(cgEvent: cg)))
        }
        XCTAssertEqual(board.taken.count, 4, "every event of a swipe that began sideways")
        XCTAssertEqual(list.contentView.bounds.minY, 0)
        _ = rig
    }

    func testAListAloneKeepsASwipeThatBeganSideways() throws {
        let rig = Rig(Color.clear)
        let board = Board(frame: NSRect(x: 0, y: 0, width: 300, height: 400))
        let content = NSHostingView(rootView: NativeScroll { self.rows() }.frame(width: 300, height: 400))
        content.frame = NSRect(x: 0, y: 0, width: 300, height: 400)
        board.documentView = content
        rig.window.contentView = board
        rig.settle()
        let list = try XCTUnwrap(rig.scrolls.first { $0 is BoostedScrollView })
        list.scrollWheel(with: try wheel(across: -30, along: -4))
        XCTAssertTrue(board.taken.isEmpty, "nothing around it scrolls sideways: it scrolls by what there is of up and down")
    }

    // MARK: A board that AppKit scrolls

    private func columns(_ count: Int) -> some View {
        NativeSidewaysScroll {
            HStack(spacing: 0) {
                ForEach(0..<count, id: \.self) { _ in NativeScroll { self.rows() }.frame(width: 200) }
            }
            .frame(maxHeight: .infinity)
        }
    }

    /// The list in a board, and the board's own scroll view around it.
    private func nested(_ rig: Rig) throws -> (list: NSScrollView, board: NSScrollView) {
        let list = try XCTUnwrap(rig.scrolls.first { $0 is BoostedScrollView })
        var around: NSScrollView?, view = list.superview
        while let current = view, around == nil { around = current as? NSScrollView; view = current.superview }
        return (list, try XCTUnwrap(around, "the list is not inside the board's scroll view"))
    }

    func testABoardIsAsWideAsItsColumnsAndAsTallAsTheRoom() throws {
        let rig = Rig(columns(4))
        let board = try nested(rig).board
        XCTAssertEqual(board.documentView?.frame.size, NSSize(width: 800, height: 400))
        XCTAssertEqual(rig.scrolls.filter { $0 is BoostedScrollView }.count, 4)
        // Narrower than the room: the room's width, the columns from its leading edge.
        let narrow = Rig(columns(1))
        let (list, around) = try nested(narrow)
        XCTAssertEqual(around.documentView?.frame.size, NSSize(width: 300, height: 400))
        XCTAssertEqual(list.convert(list.bounds, to: nil).minX, 0)
        XCTAssertEqual(list.frame.size, NSSize(width: 200, height: 400))
    }

    func testAScrollHandedOnFromAListReachesTheBoard() throws {
        let rig = Rig(columns(4))
        let (list, board) = try nested(rig)
        var next = list.nextResponder
        while let current = next, current !== board { next = current.nextResponder }
        XCTAssertTrue(next === board)
    }

    /// What the board is AppKit's for: under SwiftUI's own scroll view a list is scrolled on the main thread.
    func testListsInABoardMayBeScrolledOffTheMainThread() throws {
        let selector = NSSelectorFromString("_isConcurrentScrollingCompatible")
        typealias Answer = @convention(c) (AnyObject, Selector) -> Bool
        func compatible(_ scroll: NSScrollView) -> Bool { unsafeBitCast(scroll.method(for: selector), to: Answer.self)(scroll, selector) }
        let rig = Rig(columns(4))
        let (list, board) = try nested(rig)
        guard list.responds(to: selector) else { throw XCTSkip("AppKit no longer answers this") }
        XCTAssertTrue(compatible(list))
        XCTAssertTrue(compatible(board))
        let swiftUI = Rig(ScrollView(.horizontal) {
            HStack(spacing: 0) { ForEach(0..<4, id: \.self) { _ in NativeScroll { self.rows() }.frame(width: 200, height: 400) } }
        })
        XCTAssertFalse(compatible(try nested(swiftUI).list), "should this pass one day, SwiftUI's scroll view would do for a board")
    }

    func testADropOnAListReachesWhatTakesDropsAroundIt() throws {
        let seen = Seen()
        let rig = Rig(NativeScroll { self.rows() }
            .dropDestination(for: String.self) { items, _ in
                seen.dropped += items
                return true
            })
        let point = NSPoint(x: 150, y: 200)
        let target = try XCTUnwrap(rig.dragTarget(at: point), "nothing takes a drag there")
        XCTAssertFalse(target is QuietHostingView<AnyView>, "the list's own hosting view would take the drag and have no use for it")
        XCTAssertNil(target.enclosingScrollView, "the list's own hosting view would take the drag and have no use for it")
        let drag = ProbeDrag(text: "ticket-7", at: point, in: rig.window)
        let destination = target as NSDraggingDestination
        let operation = destination.draggingEntered?(drag) ?? []
        XCTAssertNotEqual(operation, [])
        XCTAssertTrue(destination.prepareForDragOperation?(drag) ?? true)
        XCTAssertTrue(destination.performDragOperation?(drag) ?? false)
        rig.settle(0.3)
        XCTAssertEqual(seen.dropped, ["ticket-7"])
    }
}

/// A text dragged over a window, as AppKit describes it to the view under the pointer.
@MainActor
private final class ProbeDrag: NSObject, NSDraggingInfo {
    let draggingPasteboard: NSPasteboard
    let draggingLocation: NSPoint
    weak var window: NSWindow?

    init(text: String, at point: NSPoint, in window: NSWindow) {
        draggingPasteboard = NSPasteboard(name: NSPasteboard.Name("wn-test-\(UUID().uuidString)"))
        draggingPasteboard.clearContents()
        draggingPasteboard.setString(text, forType: .string)
        draggingLocation = point
        self.window = window
    }

    deinit { draggingPasteboard.releaseGlobally() }

    var draggingDestinationWindow: NSWindow? { window }
    var draggingSourceOperationMask: NSDragOperation { [.copy, .move, .generic] }
    var draggedImageLocation: NSPoint { draggingLocation }
    var draggedImage: NSImage? { nil }
    var draggingSource: Any? { nil }
    var draggingSequenceNumber: Int { 1 }
    var draggingFormation: NSDraggingFormation = .default
    var animatesToDestination = false
    var numberOfValidItemsForDrop = 1
    var springLoadingHighlight: NSSpringLoadingHighlight { .none }
    func slideDraggedImage(to screenPoint: NSPoint) {}
    func enumerateDraggingItems(options: NSDraggingItemEnumerationOptions = [], for view: NSView?, classes: [AnyClass],
                                searchOptions: [NSPasteboard.ReadingOptionKey: Any] = [:],
                                using block: @escaping (NSDraggingItem, Int, UnsafeMutablePointer<ObjCBool>) -> Void) {}
    func resetSpringLoading() {}
}
