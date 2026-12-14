import SwiftUI
import XCTest
@testable import CoreUI

/// What a comment's copy button puts on the clipboard, and that a comment is one text to drag across.
final class BodyPlainTextTests: XCTestCase {
    private let comment = "<p><strong>Update follow BOSS</strong></p><ul><li>Remove 2 button “Receive addres” and “Add Wallet”.</li>"
        + "<li>Default is collection account in the wallet.</li></ul>"

    func testAnHtmlCommentIsCopiedAsTheLinesItShows() {
        XCTAssertEqual(RichBodyText.plainText(comment, html: true),
                       "Update follow BOSS\n• Remove 2 button “Receive addres” and “Add Wallet”.\n• Default is collection account in the wallet.")
    }

    func testMarkdownIsCopiedAsWritten() {
        XCTAssertEqual(RichBodyText.plainText("  **done** in `main`\n\n- one\n", html: false), "**done** in `main`\n\n- one")
    }

    func testListsQuotesCodeAndTablesKeepTheirShape() {
        let blocks: [BodyBlock] = [
            .text(AttributedString("Steps"), level: 2),
            .list(ordered: true, start: 3, items: [
                [.text(AttributedString("open"), level: 0), .list(ordered: false, start: 1, items: [[.text(AttributedString("the wallet"), level: 0)]])],
                [.text(AttributedString("tap"), level: 0)],
            ]),
            .quote([.text(AttributedString("as agreed"), level: 0)]),
            .code("let a = 1\nlet b = 2"),
            .table([[BodyTableCell(text: AttributedString("a"), head: true), BodyTableCell(text: AttributedString("b"), head: true)],
                    [BodyTableCell(text: AttributedString("1")), BodyTableCell(text: AttributedString("2"))]]),
            .rule,
            .image(url: "https://x.test/a.png", alt: "", width: nil),
        ]
        XCTAssertEqual(BodyPlainText.of(blocks), """
            Steps
            3. open
               • the wallet
            4. tap
            > as agreed
            let a = 1
            let b = 2
            a\tb
            1\t2
            ---
            https://x.test/a.png
            """)
    }

    /// A paragraph and the list under it are one text: a drag that starts in one goes on into the other.
    func testAnHtmlCommentFlowsIntoOneSelectableText() {
        let flowing = FlowingBlocks(heading: { _ in .body })
        let segments = flowing.segments(HtmlBlocks.parse(comment))
        XCTAssertEqual(segments.count, 1)
        guard case .text(let text)? = segments.first else { return XCTFail("not a text") }
        let shown = String(text.characters)
        XCTAssertTrue(shown.hasPrefix("Update follow BOSS"))
        XCTAssertTrue(shown.contains("Remove 2 button") && shown.contains("Default is collection account"))
    }
}
