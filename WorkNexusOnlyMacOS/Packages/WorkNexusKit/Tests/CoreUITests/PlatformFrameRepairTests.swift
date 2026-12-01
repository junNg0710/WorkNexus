import AppKit
@testable import CoreUI
import SwiftUI
import XCTest

/// Not in the Flutter app: a list whose AppKit container was left smaller than the list takes clicks again.
@MainActor
final class PlatformFrameRepairTests: XCTestCase {
    @Observable final class Count { var header = 0; var row = 0 }

    /// A header button over a list of buttons, clipped to a rounded card as the app's content is.
    private struct Card: View {
        let count: Count
        var body: some View {
            VStack(spacing: 0) {
                Button { count.header += 1 } label: { Color.red.frame(height: 40) }.buttonStyle(.plain)
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(0..<40, id: \.self) { _ in
                            Button { count.row += 1 } label: { Color.blue.frame(maxWidth: .infinity).frame(height: 30) }.buttonStyle(.plain)
                        }
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
    }

    private func spin(_ seconds: Double) { RunLoop.main.run(until: Date().addingTimeInterval(seconds)) }

    private func click(_ window: NSWindow, at point: NSPoint) {
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            window.sendEvent(NSEvent.mouseEvent(with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                                                windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!)
        }
        spin(0.2)
    }

    private func window(_ count: Count) -> NSWindow {
        let w = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 900, height: 400), styleMask: [.borderless], backing: .buffered, defer: false)
        w.contentView = NSHostingView(rootView: Card(count: count))
        w.orderBack(nil)
        spin(0.4)
        return w
    }

    /// The list's row under a point 50 pt from the window's right edge.
    private let row = NSPoint(x: 850, y: 200)

    func testALaidOutWindowHasNoShortContainerAlsoAfterItIsResized() throws {
        let w = window(Count())
        defer { w.orderOut(nil) }
        let root = try XCTUnwrap(w.contentView)
        XCTAssertTrue(PlatformFrameRepair.shortContainers(under: root).isEmpty)
        w.setContentSize(NSSize(width: 1200, height: 500)); spin(0.3)
        XCTAssertTrue(PlatformFrameRepair.shortContainers(under: root).isEmpty)
        XCTAssertEqual(PlatformFrameRepair.repair(in: w), [])
    }

    func testAListInAContainerLeftShortTakesClicksAgainOnceRepaired() throws {
        let count = Count()
        let w = window(count)
        defer { w.orderOut(nil) }
        let root = try XCTUnwrap(w.contentView)
        click(w, at: row)
        XCTAssertEqual(count.row, 1, "the list takes a click to start with")

        // Left behind as it was seen: the scroll view whole (it drew all of the list), its container 300 pt narrower.
        // A container that changes size sizes its scroll view with it, so the scroll view is widened again after.
        let scroll = try XCTUnwrap(sequence(first: try XCTUnwrap(root.hitTest(row))) { $0.superview }.first { $0 is NSScrollView })
        let container = try XCTUnwrap(scroll.superview)
        XCTAssertTrue(PlatformFrameRepair.isContainer(container))
        container.frame.size.width -= 300
        scroll.frame.size.width += 300
        spin(0.3)
        XCTAssertEqual(scroll.frame.width, 900, "nothing puts the two together again by itself")
        XCTAssertEqual(container.frame.width, 600)
        XCTAssertTrue(root.hitTest(row) === root, "AppKit finds the root view under the pointer, as in the log")
        click(w, at: row)
        XCTAssertEqual(count.row, 1, "and the click dies")
        click(w, at: NSPoint(x: 850, y: 380))
        XCTAssertEqual(count.header, 1, "what is not in the list still answers")

        let said = PlatformFrameRepair.repair(in: w)
        XCTAssertEqual(said, ["its container was 600×360 around a list of 900×360 at 0,40"])
        XCTAssertFalse(root.hitTest(row) === root)
        click(w, at: row)
        XCTAssertEqual(count.row, 2)
        XCTAssertTrue(PlatformFrameRepair.shortContainers(under: root).isEmpty)
    }

    func testLookingAWindowOverCostsLittle() throws {
        let root = NSView(frame: CGRect(x: 0, y: 0, width: 1920, height: 1050))
        var parents = [root]
        for i in 0..<3000 {
            let v = NSView(frame: CGRect(x: 0, y: 0, width: 100, height: 20))
            parents[i % parents.count].addSubview(v)
            if i % 4 == 0 { parents.append(v) }
        }
        let began = Date()
        for _ in 0..<20 { XCTAssertTrue(PlatformFrameRepair.shortContainers(under: root).isEmpty) }
        let each = Date().timeIntervalSince(began) / 20
        print("PLATFORMREPAIR walk of 3000 views: \(Int(each * 1_000_000)) µs")
        XCTAssertLessThan(each, 0.004, "a click must not wait on it")
    }

    /// What a click made again is logged with: the wide views that stop left of it, on its line.
    func testWideViewsEndingLeftOfAClickAreNamed() {
        let w = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 900, height: 400), styleMask: [.borderless], backing: .buffered, defer: false)
        let root = NSView(frame: CGRect(x: 0, y: 0, width: 900, height: 400))
        w.contentView = root
        let short = NSView(frame: CGRect(x: 100, y: 0, width: 500, height: 300)), narrow = NSView(frame: CGRect(x: 0, y: 0, width: 80, height: 400))
        root.addSubview(short); root.addSubview(narrow)
        XCTAssertEqual(PlatformFrameRepair.viewsEnding(leftOf: NSPoint(x: 700, y: 200), in: w), ["NSView 100…600"])
        XCTAssertEqual(PlatformFrameRepair.viewsEnding(leftOf: NSPoint(x: 300, y: 200), in: w), [], "a click inside it is not left of it")
        XCTAssertEqual(PlatformFrameRepair.viewsEnding(leftOf: NSPoint(x: 700, y: 350), in: w), [], "nor one above it")
    }
}
