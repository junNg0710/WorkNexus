import AppKit
@testable import CoreUI
import SwiftUI
import XCTest

/// Not in the Flutter app: a small button answers a click beside its glyph, and takes no more room for it.
@MainActor
final class AppSmallButtonTests: XCTestCase {
    private final class Count { var presses = 0 }
    private static let glyph: CGFloat = 12, reach: CGFloat = 8

    /// How often a click `dx` right of the middle of a 100 pt window presses the button `make` puts there.
    private func presses<V: View>(clicking dx: CGFloat, _ make: (@escaping () -> Void) -> V) -> Int {
        let count = Count()
        let w = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 100, height: 100), styleMask: [.borderless], backing: .buffered, defer: false)
        w.contentView = NSHostingView(rootView: make { count.presses += 1 }.frame(width: 100, height: 100))
        w.orderBack(nil)
        defer { w.orderOut(nil) }
        w.contentView?.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            w.sendEvent(NSEvent.mouseEvent(with: type, location: NSPoint(x: 50 + dx, y: 50), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                                           windowNumber: w.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!)
        }
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        return count.presses
    }

    private var mark: some View { Color.red.frame(width: Self.glyph, height: Self.glyph) }

    func testAPlainButtonAnswersOnlyOnItsLabel() {
        XCTAssertEqual(presses(clicking: 0) { act in Button(action: act) { self.mark }.buttonStyle(.plain) }, 1, "a click reaches a button in this window")
        XCTAssertEqual(presses(clicking: 11) { act in Button(action: act) { self.mark }.buttonStyle(.plain) }, 0)
        XCTAssertEqual(presses(clicking: 11) { act in Button(action: act) { self.mark.contentShape(Rectangle().inset(by: -Self.reach)) }.buttonStyle(.plain) }, 0,
                       "a content shape larger than the label does not help: why the label is grown instead")
    }

    func testAClickBesideTheGlyphPressesIt() {
        XCTAssertEqual(presses(clicking: 0) { act in AppSmallButton(outset: Self.reach, action: act) { self.mark } }, 1)
        XCTAssertEqual(presses(clicking: 11) { act in AppSmallButton(outset: Self.reach, action: act) { self.mark } }, 1)
        XCTAssertEqual(presses(clicking: -13) { act in AppSmallButton(outset: Self.reach, action: act) { self.mark } }, 1)
        XCTAssertEqual(presses(clicking: 17) { act in AppSmallButton(outset: Self.reach, action: act) { self.mark } }, 0, "past the reach is a miss")
    }

    /// Two in a row take the room of their two glyphs: the reach is not added to the layout.
    func testItTakesNoMoreRoomThanItsLabel() {
        let size = NSHostingView(rootView: HStack(spacing: 0) {
            AppSmallButton(outset: Self.reach, action: {}) { self.mark }
            AppSmallButton(outset: Self.reach, action: {}) { self.mark }
        }).fittingSize
        XCTAssertEqual(size, CGSize(width: Self.glyph * 2, height: Self.glyph))
    }
}
