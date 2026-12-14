import AppKit
import SwiftUI
import XCTest
@testable import CoreUI

/// A list in a place SwiftUI keeps off screen is not hidden for AppKit: `isSeen` is how it is told from one that shows.
@MainActor
final class ViewSeenTests: XCTestCase {
    private let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 300, height: 400), styleMask: [.borderless], backing: .buffered, defer: false)

    override func tearDown() async throws {
        window.orderOut(nil)
        try await super.tearDown()
    }

    /// The hosting view the rows of a list are drawn in, as `KeptAlive` shows or hides the place around it.
    private func rows(shown: Bool) throws -> NSView {
        let root = NSHostingView(rootView: NativeScroll {
            ForEach(0..<20, id: \.self) { _ in Color.red.frame(height: 50) }
        }.opacity(shown ? 1 : 0).allowsHitTesting(shown).frame(width: 300, height: 400))
        window.contentView = root
        window.orderBack(nil)
        for _ in 0..<10 { root.layoutSubtreeIfNeeded(); RunLoop.main.run(until: Date().addingTimeInterval(0.02)) }
        func find(_ view: NSView) -> NSScrollView? {
            if let found = view as? NSScrollView { return found }
            for child in view.subviews { if let found = find(child) { return found } }
            return nil
        }
        return try XCTUnwrap(find(root)?.documentView?.subviews.first)
    }

    func testAListInAPlaceKeptOffScreenIsNotSeen() throws {
        let hidden = try rows(shown: false)
        XCTAssertFalse(hidden.isHiddenOrHasHiddenAncestor, "AppKit takes it for showing: it still tracks the pointer")
        XCTAssertFalse(hidden.isSeen)
        XCTAssertTrue(try rows(shown: true).isSeen)
    }

    func testAViewHiddenOrOutOfAWindowIsNotSeen() {
        let outer = NSView(frame: NSRect(x: 0, y: 0, width: 100, height: 100)), inner = NSView(frame: outer.bounds)
        outer.addSubview(inner)
        XCTAssertFalse(inner.isSeen, "in no window")
        window.contentView = outer
        XCTAssertTrue(inner.isSeen)
        outer.isHidden = true
        XCTAssertFalse(inner.isSeen)
        outer.isHidden = false; inner.alphaValue = 0
        XCTAssertFalse(inner.isSeen)
        inner.alphaValue = 0.5
        XCTAssertTrue(inner.isSeen, "fading counts as showing")
    }
}
