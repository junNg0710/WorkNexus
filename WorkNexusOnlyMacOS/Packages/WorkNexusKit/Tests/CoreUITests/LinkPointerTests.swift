import AppKit
import SwiftUI
import XCTest
@testable import CoreUI

/// The hand shows over the links of a text, found in the layout SwiftUI drew it with.
@MainActor
final class LinkPointerTests: XCTestCase {
    private final class Laid { var layouts: [(layout: Text.Layout, origin: CGPoint)] = [] }

    /// `text` as a selectable `Text` `width` wide, with the layout SwiftUI gave it.
    private func layout(_ text: AttributedString, width: CGFloat) throws -> (layout: Text.Layout, origin: CGPoint) {
        let laid = Laid()
        let view = Text(text).font(.system(size: 14)).lineSpacing(4).textSelection(.enabled)
            .backgroundPreferenceValue(Text.LayoutKey.self) { layouts in
                GeometryReader { proxy in
                    let _ = laid.layouts = layouts.map { ($0.layout, proxy[$0.origin]) }
                    Color.clear
                }
            }
            .frame(width: width, alignment: .topLeading).fixedSize(horizontal: false, vertical: true)
        let host = NSHostingView(rootView: view)
        host.frame = NSRect(x: 0, y: 0, width: width, height: 600)
        let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.contentView = host
        for _ in 0..<10 { host.layoutSubtreeIfNeeded(); RunLoop.main.run(until: Date().addingTimeInterval(0.02)) }
        return try XCTUnwrap(laid.layouts.first)
    }

    private func link(_ words: String) -> AttributedString {
        var out = AttributedString(words)
        out.link = URL(string: "https://example.com/a")
        return out
    }

    private func width(of words: String) -> CGFloat {
        NSAttributedString(string: words, attributes: [.font: NSFont.systemFont(ofSize: 14)]).size().width
    }

    func testEachLinkBoxKnowsWhereItGoes() throws {
        var other = AttributedString("https://other.org")
        other.link = URL(string: "https://other.org")
        let text = link("https://example.com/a") + AttributedString(" or ") + other
        let laid = try layout(text, width: 600)
        let boxes = TextLinkRects.boxes(in: laid.layout, at: laid.origin, text: text)
        XCTAssertEqual(boxes.map(\.url.absoluteString), ["https://example.com/a", "https://other.org"])
        XCTAssertLessThan(try XCTUnwrap(boxes.first).rect.maxX, try XCTUnwrap(boxes.last).rect.minX)
    }

    func testALinkInOneLineIsWhereItsGlyphsAre() throws {
        let text = AttributedString("see ") + link("https://example.com/a") + AttributedString(" and plain words")
        let laid = try layout(text, width: 600)
        let rects = TextLinkRects.rects(in: laid.layout, at: laid.origin, text: text)
        XCTAssertEqual(rects.count, 1)
        let rect = try XCTUnwrap(rects.first)
        XCTAssertEqual(rect.minX, width(of: "see "), accuracy: 1)
        XCTAssertEqual(rect.width, width(of: "https://example.com/a"), accuracy: 1.5)
        XCTAssertTrue(TextLinkRects.rects(in: laid.layout, at: laid.origin, text: AttributedString("no links here")).isEmpty)
    }

    /// A chat message from a bot: a line with emoji, a short blank line between blocks, list rows with links. Laid out
    /// again with one font the links were lines away from where they are drawn.
    func testLinksFurtherDownAMessageAreOnTheirOwnLines() throws {
        var gap = AttributedString("\n"); gap.font = .system(size: 4)
        var text = AttributedString("✨ a👨‍👩‍👧b title 🔨\n") + gap
        text += AttributedString("•  ⚠️ ") + link("Bug #7755 · a first link") + AttributedString("\n")
        text += AttributedString("•  plain words, then ") + link("the second") + AttributedString(" and more\n\nlast ") + link("third")
        let laid = try layout(text, width: 600)
        let lines = Array(laid.layout).map(\.typographicBounds.rect)
        XCTAssertEqual(lines.count, 6, "title, the gap, two rows, a blank line, the last")
        let rects = TextLinkRects.rects(in: laid.layout, at: laid.origin, text: text)
        XCTAssertEqual(rects.count, 3)
        guard rects.count == 3 else { return }
        XCTAssertEqual(rects[0].midY, lines[2].midY, accuracy: 1)
        XCTAssertEqual(rects[0].width, width(of: "Bug #7755 · a first link"), accuracy: 2)
        XCTAssertEqual(rects[1].midY, lines[3].midY, accuracy: 1)
        XCTAssertEqual(rects[1].minX, width(of: "•  plain words, then "), accuracy: 1.5)
        XCTAssertEqual(rects[1].width, width(of: "the second"), accuracy: 1.5)
        XCTAssertEqual(rects[2].midY, lines[5].midY, accuracy: 1)
        XCTAssertEqual(rects[2].minX, width(of: "last "), accuracy: 1)
    }

    func testALinkThatWrapsHasABoxOnEachLine() throws {
        let words = "a long link that will not fit on one line of this narrow text at all"
        let text = AttributedString("first paragraph\nsee ") + link(words) + AttributedString(" end")
        let laid = try layout(text, width: 160)
        let rects = TextLinkRects.rects(in: laid.layout, at: laid.origin, text: text)
        XCTAssertGreaterThan(rects.count, 2)
        XCTAssertEqual(rects.first?.minX ?? 0, width(of: "see "), accuracy: 1)
        for rect in rects.dropFirst() { XCTAssertEqual(rect.minX, 0, accuracy: 0.5, "a wrapped line starts at the edge") }
        XCTAssertEqual(Set(rects.map { $0.minY.rounded() }).count, rects.count, "one a line")
        // Nothing on the first paragraph.
        let firstLine = try XCTUnwrap(Array(laid.layout).first).typographicBounds.rect
        XCTAssertFalse(rects.contains { $0.intersects(firstLine) })
    }

    func testWhereLinksAndParagraphsStartCountsInUTF16() {
        let text = AttributedString("a🔨\n") + link("b👨‍👩‍👧") + AttributedString("\n\nc")
        // "a🔨\n" is 4 units; the family is 8.
        XCTAssertEqual(TextLinkRects.linkRanges(text), [4..<13])
        XCTAssertEqual(TextLinkRects.paragraphStarts(text), [0, 4, 14, 15])
    }

    /// Texts with links are in every row of some chats: tracking them must not cost a list being built.
    func testTextsNotPointedAtCostNoMoreToLayOut() {
        func time(_ pointer: Bool) -> Double {
            let text = AttributedString("•  ⚠️ words before ") + link("Bug #7755 · a link in the row") + AttributedString(" and words after it\nsecond line")
            let view = VStack(alignment: .leading) {
                ForEach(0..<300, id: \.self) { _ in
                    if pointer { Text(text).textSelection(.enabled).linkPointer(text) } else { Text(text).textSelection(.enabled) }
                }
            }.frame(width: 500)
            let began = CFAbsoluteTimeGetCurrent()
            let host = NSHostingView(rootView: view)
            host.frame = NSRect(x: 0, y: 0, width: 500, height: 12000)
            let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
            window.contentView = host
            host.layoutSubtreeIfNeeded()
            host.displayIfNeeded()
            return (CFAbsoluteTimeGetCurrent() - began) * 1000
        }
        _ = time(false)
        let plain = (0..<3).map { _ in time(false) }.min() ?? 0, tracked = (0..<3).map { _ in time(true) }.min() ?? 0
        print("LINKPOINTER 300 texts: plain \(plain) ms, with the pointer \(tracked) ms")
        XCTAssertLessThan(tracked, plain * 1.5 + 5)
    }
}
