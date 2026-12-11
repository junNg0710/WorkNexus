import AppKit
import SwiftUI
import XCTest
@testable import CoreUI

/// A small editor (a comment box) stays one to write in with a screenshot in it: it grows with its text, shows a
/// picture small, and lets the page around it scroll.
@MainActor
final class RichEditorBoxTests: XCTestCase {
    private let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 400, height: 600), styleMask: [.borderless], backing: .buffered, defer: false)

    override func tearDown() async throws {
        window.orderOut(nil)
        try await super.tearDown()
    }

    private func settle(_ seconds: TimeInterval = 0.4) {
        let end = Date().addingTimeInterval(seconds)
        while Date() < end {
            window.contentView?.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.02))
        }
        window.contentView?.layoutSubtreeIfNeeded()
    }

    private func scrollView(in view: NSView?) -> EditorScrollView? {
        guard let view else { return nil }
        if let found = view as? EditorScrollView { return found }
        for child in view.subviews { if let found = scrollView(in: child) { return found } }
        return nil
    }

    private func lines(_ count: Int) -> RichDocument {
        HtmlEditing.document(from: (0..<count).map { "<p>line \($0)</p>" }.joined())
    }

    func testABoxGrowsWithItsTextUpToWhereItScrolls() throws {
        let controller = HtmlEditingController()
        window.contentView = NSHostingView(rootView: VStack(spacing: 0) {
            RichTextEditor(controller: controller, minHeight: 96, maxHeight: 240)
            Spacer(minLength: 0)
        }.frame(width: 400, height: 600))
        window.orderBack(nil)
        settle()
        let box = try XCTUnwrap(scrollView(in: window.contentView))
        XCTAssertEqual(box.frame.height, 96, "empty: a few lines tall")

        controller.document = lines(8)
        controller.onExternalChange?()
        settle()
        let text = try XCTUnwrap(box.documentView as? NSTextView)
        let written = try XCTUnwrap(text.layoutManager?.usedRect(for: try XCTUnwrap(text.textContainer)).height)
        XCTAssertEqual(box.frame.height, (written + text.textContainerInset.height * 2).rounded(.up), "as tall as what is written")
        XCTAssertGreaterThan(box.frame.height, 96)
        XCTAssertLessThan(box.frame.height, 240)

        controller.document = lines(40)
        controller.onExternalChange?()
        settle()
        XCTAssertEqual(box.frame.height, 240, "no taller: from here it scrolls")
        XCTAssertGreaterThan(text.frame.height, 240)

        controller.document = lines(1)
        controller.onExternalChange?()
        settle()
        XCTAssertEqual(box.frame.height, 96, "and small again once the text is gone")
    }

    func testAnEditorWithNoLimitKeepsTheHeightItIsGiven() throws {
        let controller = HtmlEditingController()
        window.contentView = NSHostingView(rootView: RichTextEditor(controller: controller, minHeight: 120).frame(width: 400).fixedSize(horizontal: false, vertical: true))
        window.orderBack(nil)
        settle()
        let box = try XCTUnwrap(scrollView(in: window.contentView))
        XCTAssertEqual(box.frame.height, 120)
        controller.document = lines(30)
        controller.onExternalChange?()
        settle()
        XCTAssertEqual(box.frame.height, 120)
        // What does not fit is scrolled to: the text was once no taller than the editor shows, the rest out of reach.
        XCTAssertGreaterThan(try XCTUnwrap(box.documentView).frame.height, 400)
    }

    // MARK: Pictures

    func testAPictureShowsNoTallerThanTheBoxAllows() {
        // A phone's screenshot: at full width it was taller than the box, with no line of the text left in view.
        let phone = CGSize(width: 1170, height: 2532)
        XCTAssertEqual(RichImageAttachment.fitted(phone, width: nil, maxWidth: 500, maxHeight: 160), CGSize(width: 74, height: 160))
        XCTAssertEqual(RichImageAttachment.fitted(phone, width: 300, maxWidth: 500, maxHeight: 160), CGSize(width: 74, height: 160))
        // Small enough already: as it is.
        XCTAssertEqual(RichImageAttachment.fitted(CGSize(width: 200, height: 100), width: nil, maxWidth: 500, maxHeight: 160), CGSize(width: 200, height: 100))
        // Wide: the width decides.
        XCTAssertEqual(RichImageAttachment.fitted(CGSize(width: 2000, height: 400), width: nil, maxWidth: 500, maxHeight: 160), CGSize(width: 500, height: 100))
        // No limit on the height (a description): the width alone, as before.
        let full = RichImageAttachment.fitted(phone, width: nil, maxWidth: 500, maxHeight: nil)
        XCTAssertEqual(full.width, 500)
        XCTAssertEqual(full.height, 2532 * 500 / 1170, accuracy: 0.01)
    }

    // MARK: The wheel

    /// What stands in for the page: a scroll view that counts the scrolls handed on to it.
    private final class Page: NSScrollView {
        var taken = 0
        override func scrollWheel(with event: NSEvent) { taken += 1 }
    }

    private func wheel(_ along: Int32) throws -> NSEvent {
        let cg = try XCTUnwrap(CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 1, wheel1: along, wheel2: 0, wheel3: 0))
        return try XCTUnwrap(NSEvent(cgEvent: cg))
    }

    func testAnEditorWithNothingToScrollHandsTheWheelToThePage() throws {
        let page = Page(frame: NSRect(x: 0, y: 0, width: 400, height: 300))
        let content = NSView(frame: NSRect(x: 0, y: 0, width: 400, height: 900))
        let editor = EditorScrollView(frame: NSRect(x: 0, y: 0, width: 400, height: 100))
        let text = NSView(frame: NSRect(x: 0, y: 0, width: 400, height: 60))
        editor.documentView = text
        content.addSubview(editor)
        page.documentView = content
        window.contentView = page
        window.orderBack(nil)
        settle(0.1)

        editor.scrollWheel(with: try wheel(-20))
        XCTAssertEqual(page.taken, 1, "all of the text shows: the page scrolls")

        text.setFrameSize(NSSize(width: 400, height: 500))
        settle(0.1)
        editor.scrollWheel(with: try wheel(-20))
        XCTAssertEqual(page.taken, 1, "more text than shows: the editor scrolls it")
    }

    func testTheEditorsScrollViewLeavesAListAroundItOffTheMainThread() {
        XCTAssertTrue(EditorScrollView.isCompatibleWithResponsiveScrolling)
    }
}
