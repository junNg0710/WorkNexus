import AppKit
import XCTest
@testable import SharedKit

/// While the search is open its field has the keyboard: something else of the window that takes it gives it back, and
/// the text it opened with is selected, so typing replaces it.
@MainActor
final class SpotlightKeyboardTests: XCTestCase {
    private var window: NSWindow!
    private var field: NSTextField!
    private var other: NSTextView!

    override func setUp() async throws {
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 400, height: 200), styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let content = NSView(frame: NSRect(x: 0, y: 0, width: 400, height: 200))
        field = NSTextField(frame: NSRect(x: 20, y: 150, width: 300, height: 24))
        field.stringValue = "last search"
        other = NSTextView(frame: NSRect(x: 20, y: 20, width: 300, height: 80))
        content.addSubview(field); content.addSubview(other)
        window.contentView = content
    }

    override func tearDown() async throws { window.close() }

    private func keeper(selectsText: Bool) -> SpotlightKeyboard.KeeperView {
        let keeper = SpotlightKeyboard.KeeperView(selectsText: selectsText)
        keeper.frame = NSRect(x: 0, y: 140, width: 400, height: 44)          // behind the field's row
        return keeper
    }

    /// Lets what the keeper put on the main queue, and its checks, run.
    private func wait(_ seconds: Double) async {
        let end = Date().addingTimeInterval(seconds)
        while Date() < end { RunLoop.main.run(until: Date().addingTimeInterval(0.02)); await Task.yield() }
    }

    func testTheFieldGetsTheKeyboardWithItsTextSelected() async {
        XCTAssertTrue(window.makeFirstResponder(other))
        let keeper = keeper(selectsText: true)
        window.contentView?.addSubview(keeper)
        defer { keeper.stop() }
        await wait(0.1)
        XCTAssertTrue(SpotlightKeyboard.KeeperView.holds(field, in: window))
        let editor = window.firstResponder as? NSTextView
        XCTAssertEqual(editor?.selectedRange(), NSRange(location: 0, length: "last search".utf16.count))
        XCTAssertNil(keeper.hitTest(NSPoint(x: 10, y: 10)), "clicks go to what is under it")
    }

    func testWhatTakesTheKeyboardFromTheFieldGivesItBack() async {
        let keeper = keeper(selectsText: false)
        window.contentView?.addSubview(keeper)
        defer { keeper.stop() }
        await wait(0.1)
        XCTAssertTrue(SpotlightKeyboard.KeeperView.holds(field, in: window))
        // A chat's input, built behind the search, takes it straight from AppKit.
        XCTAssertTrue(window.makeFirstResponder(other))
        XCTAssertFalse(SpotlightKeyboard.KeeperView.holds(field, in: window))
        await wait(SpotlightKeyboard.KeeperView.checkEvery + 0.15)
        XCTAssertTrue(SpotlightKeyboard.KeeperView.holds(field, in: window))
    }

    func testOnceClosedItLeavesTheKeyboardAlone() async {
        let keeper = keeper(selectsText: false)
        window.contentView?.addSubview(keeper)
        await wait(0.1)
        keeper.removeFromSuperview()                 // the search closed
        XCTAssertTrue(window.makeFirstResponder(other))
        await wait(SpotlightKeyboard.KeeperView.checkEvery + 0.15)
        XCTAssertTrue(window.firstResponder === other)
    }

    func testTheLogNamesWhatHadTheKeyboardButNotWhatItHeld() {
        XCTAssertEqual(SpotlightKeyboard.KeeperView.describe(nil), "nothing")
        XCTAssertEqual(SpotlightKeyboard.KeeperView.describe(other), "NSTextView")
    }
}
