import AppKit
import CoreUI
import SwiftUI
import XCTest
@testable import FeatureChat

/// A right-click in a chat's message list always gets the app's menu: the message's text menu on its text, its whole
/// menu elsewhere on it, and copying on text no message answered for.
@MainActor
final class ChatRightClickTests: XCTestCase {
    private func window() throws -> (NSWindow, NSHostingView<some View>) {
        let view = VStack(alignment: .leading, spacing: 40) {
            Text("A message the user can select").textSelection(.enabled)
            Text("Its translation, selectable too").textSelection(.enabled)
        }
        .padding(20).frame(width: 400, height: 200, alignment: .topLeading)
        let host = NSHostingView(rootView: view)
        host.frame = NSRect(x: 0, y: 0, width: 400, height: 200)
        let w = NSWindow(contentRect: host.frame, styleMask: [.titled], backing: .buffered, defer: false)
        w.contentView = host
        host.layoutSubtreeIfNeeded()
        return (w, host)
    }

    private func titles(_ items: [AppNativeMenu.Item]?) -> [String]? { items?.map(\.title) }

    func testTheMessageUnderThePointerAnswersOnTextAndElsewhere() async throws {
        let (w, host) = try window()
        try await Task.sleep(for: .milliseconds(200))
        host.layoutSubtreeIfNeeded()
        let row = MessageTextRightClick.CatcherView(frame: host.bounds)
        host.addSubview(row)
        row.items = { _, onText in [AppNativeMenu.Item(onText ? "text menu" : "whole menu") {}] }
        ChatRightClick.shared.add(row); defer { ChatRightClick.shared.remove(row) }
        // On the message's text and on its translation's: the text menu. On the bubble around them: the whole menu.
        XCTAssertEqual(titles(ChatRightClick.shared.menu(at: NSPoint(x: 40, y: 200 - 28), in: w)), ["text menu"])
        XCTAssertEqual(titles(ChatRightClick.shared.menu(at: NSPoint(x: 40, y: 200 - 84), in: w)), ["text menu"])
        XCTAssertEqual(titles(ChatRightClick.shared.menu(at: NSPoint(x: 380, y: 10), in: w)), ["whole menu"])
    }

    /// A chat kept behind another place is still mounted where it was, see-through: a right-click there is for what
    /// covers it (a mini app's page got the message's menu).
    func testAChatKeptBehindAnotherPlaceAnswersNothing() async throws {
        let (w, host) = try window()
        try await Task.sleep(for: .milliseconds(200))
        // As SwiftUI hides a place that is kept: a view around it with no alpha. (It takes no click itself, so that the
        // text under it is still what a click finds.)
        final class Place: NSView { override func hitTest(_ point: NSPoint) -> NSView? { nil } }
        let place = Place(frame: host.bounds)
        host.addSubview(place)
        let row = MessageTextRightClick.CatcherView(frame: place.bounds), area = MessageListRightClick.AreaView(frame: place.bounds)
        place.addSubview(area); place.addSubview(row)
        row.items = { _, onText in [AppNativeMenu.Item(onText ? "text menu" : "whole menu") {}] }
        ChatRightClick.shared.add(row); ChatRightClick.shared.addArea(area)
        defer { ChatRightClick.shared.remove(row); ChatRightClick.shared.removeArea(area) }
        let onText = NSPoint(x: 40, y: 200 - 28), beside = NSPoint(x: 380, y: 10)
        XCTAssertEqual(titles(ChatRightClick.shared.menu(at: beside, in: w)), ["whole menu"], "on screen")
        XCTAssertEqual(titles(ChatRightClick.shared.menu(at: onText, in: w)), ["text menu"])
        place.alphaValue = 0
        XCTAssertNil(ChatRightClick.shared.menu(at: beside, in: w))
        XCTAssertNil(ChatRightClick.shared.menu(at: onText, in: w), "neither its message nor its list")
        place.alphaValue = 1; place.isHidden = true
        XCTAssertNil(ChatRightClick.shared.menu(at: beside, in: w))
        place.isHidden = false
        XCTAssertEqual(titles(ChatRightClick.shared.menu(at: onText, in: w)), ["text menu"], "and again once it shows")
    }

    func testTextNoMessageAnsweredForOffersCopying() async throws {
        let (w, host) = try window()
        try await Task.sleep(for: .milliseconds(200))
        let area = MessageListRightClick.AreaView(frame: host.bounds)
        host.addSubview(area)
        ChatRightClick.shared.addArea(area); defer { ChatRightClick.shared.removeArea(area) }
        XCTAssertEqual(titles(ChatRightClick.shared.menu(at: NSPoint(x: 40, y: 200 - 28), in: w)), ["Copy text"])
        XCTAssertNil(ChatRightClick.shared.menu(at: NSPoint(x: 380, y: 10), in: w), "not on text: the click is left alone")
    }
}
