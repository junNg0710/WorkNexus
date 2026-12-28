import AppKit
import CoreDomain
import SwiftUI
import XCTest
@testable import CoreUI

/// Ported from: test/core/code_block_test.dart, test/widget/app_toast_test.dart (controller part) and the pure
/// logic of the date field / provider colours / body renderers.
@MainActor
final class WidgetLogicTests: XCTestCase {
    func testCodeBlockShowsFirstLinesUntilExpanded() {
        let code = (1...25).map { "line \($0)" }.joined(separator: "\n")
        XCTAssertEqual(CodeBlock.shownText(code, collapsedLines: 10, expanded: false).components(separatedBy: "\n").count, 10)
        XCTAssertEqual(CodeBlock.shownText(code, collapsedLines: 10, expanded: true), code)
        XCTAssertEqual(CodeBlock.shownText("a\nb", collapsedLines: 10, expanded: false), "a\nb")
        XCTAssertEqual(CodeBlock.shownText(code, collapsedLines: nil, expanded: false), code)
    }

    /// One huge line (a pasted JSON body) takes many rows once wrapped: it collapses like many short lines.
    func testCodeRowsCountWrappedRowsNotLineBreaks() {
        let font = CodeRows.font(size: 12)
        let short = CodeRows.measure("a\nb\nc", font: font, lineSpacing: 2, width: 400)
        XCTAssertEqual(short.count, 3)
        XCTAssertGreaterThan(short.rowHeight, 0)
        let json = "{" + (1...200).map { "\"key\($0)\": \"value \($0)\"" }.joined(separator: ", ") + "}"
        let wrapped = CodeRows.measure(json, font: font, lineSpacing: 2, width: 400)
        XCTAssertGreaterThan(wrapped.count, 10, "one line, many rows")
        let wider = CodeRows.measure(json, font: font, lineSpacing: 2, width: 800)
        XCTAssertLessThan(wider.count, wrapped.count)
        XCTAssertEqual(CodeRows.measure("", font: font, lineSpacing: 2, width: 400).count, 0)
    }

    func testToastsStackNewestFirstCappedAndDeduplicated() {
        let c = AppToastController()
        c.show("a"); c.show("b"); c.show("c"); c.show("d")
        XCTAssertEqual(c.toasts.map(\.message), ["d", "c", "b"])
        c.show("b", kind: .error)
        XCTAssertEqual(c.toasts.map(\.message), ["b", "d", "c"])
        XCTAssertEqual(c.toasts.first?.kind, .error)
        c.dismiss(c.toasts[0].id)
        XCTAssertEqual(c.toasts.map(\.message), ["d", "c"])
        c.dismiss(9999)
        XCTAssertEqual(c.toasts.count, 2)
    }

    func testProviderColorParsing() {
        XCTAssertEqual(ProviderColor.argb(fromHex: "#ff0000"), 0xFFFF0000)
        XCTAssertEqual(ProviderColor.argb(fromHex: "0f0"), 0xFF00FF00)
        XCTAssertNil(ProviderColor.argb(fromHex: "zzz")); XCTAssertNil(ProviderColor.argb(fromHex: nil)); XCTAssertNil(ProviderColor.argb(fromHex: "#12345"))
        XCTAssertGreaterThan(ProviderColor.luminance(0xFFFFFFFF), 0.9)
        XCTAssertLessThan(ProviderColor.luminance(0xFF000000), 0.01)
    }

    /// A time is told with the zone it is in: people in several zones read the same ticket.
    func testATimeSaysWhichZoneItIsIn() {
        let d = ISO8601DateFormatter().date(from: "2026-12-28T03:12:26Z")!
        func cal(_ id: String) -> Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: id)!; return c }
        XCTAssertEqual(AppDateFormat.format(d, withTime: true, calendar: cal("Asia/Ho_Chi_Minh")), "2026-12-28 10:12 UTC+7")
        XCTAssertEqual(AppDateFormat.format(d, withTime: true, calendar: cal("Asia/Shanghai")), "2026-12-28 11:12 UTC+8")
        XCTAssertEqual(AppDateFormat.format(d, withTime: true, calendar: cal("Asia/Kolkata")), "2026-12-28 08:42 UTC+5:30")
        XCTAssertEqual(AppDateFormat.format(d, withTime: true, calendar: cal("America/Sao_Paulo")), "2026-12-28 00:12 UTC-3")
        XCTAssertEqual(AppDateFormat.format(d, calendar: cal("Asia/Shanghai")), "2026-12-28", "a day alone has no zone to tell")
        // The zone of the day shown, not of today: Berlin is an hour further east in summer.
        let berlin = TimeZone(identifier: "Europe/Berlin")!
        XCTAssertEqual(AppDateFormat.zoneLabel(at: d, in: berlin), "UTC+1")
        XCTAssertEqual(AppDateFormat.zoneLabel(at: ISO8601DateFormatter().date(from: "2026-07-01T03:12:26Z")!, in: berlin), "UTC+2")
        XCTAssertEqual(AppDateFormat.zoneLabel(at: d, in: TimeZone(identifier: "UTC")!), "UTC")

        let now = d.addingTimeInterval(3 * 3600)
        XCTAssertTrue(formatWhen(d, now: now).hasSuffix(AppDateFormat.zoneLabel(at: d)), formatWhen(d, now: now))
        XCTAssertFalse(formatWhen(d, now: now, zone: false).contains("UTC"))
        XCTAssertFalse(formatWhen(d, now: d.addingTimeInterval(600)).contains("UTC"), "ten minutes ago needs no zone")
    }

    func testDateFormatting() {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "UTC")!
        let d = cal.date(from: DateComponents(year: 2026, month: 5, day: 26, hour: 9, minute: 5))!
        XCTAssertEqual(AppDateFormat.format(d, style: "iso", calendar: cal), "2026-05-26")
        XCTAssertEqual(AppDateFormat.format(d, style: "dmy", withTime: true, calendar: cal), "26/05/2026 09:05 UTC")
        XCTAssertEqual(AppDateFormat.format(d, style: "dmy", withTime: true, zone: false, calendar: cal), "26/05/2026 09:05")
        XCTAssertEqual(AppDateFormat.parseTime("09:05")?.hour, 9)
        XCTAssertNil(AppDateFormat.parseTime("9:5")); XCTAssertNil(AppDateFormat.parseTime("24:00")); XCTAssertNil(AppDateFormat.parseTime("12:60"))
    }

    func testBrandLogoFallsBackWithoutBundleResources() {
        for t in ProviderType.allCases { _ = BrandLogos.image(for: t, bundle: Bundle(for: Self.self)) }
        let badge = BrandLogoBadge(.zentao, size: 20)
        XCTAssertNotNil(NSHostingView(rootView: badge))
    }

    func testWorkspaceIcons() {
        XCTAssertEqual(WorkspaceIcons.symbol("rocket"), "paperplane")
        XCTAssertNil(WorkspaceIcons.symbol("nope"))
        XCTAssertEqual(WorkspaceIcons.imageData("data:image/png;base64,AQID"), Data([1, 2, 3]))
        XCTAssertNil(WorkspaceIcons.imageData("data:image/png;base64,"))
        XCTAssertNil(WorkspaceIcons.imageData("briefcase"))
    }

    func testIsHtmlBody() {
        XCTAssertTrue(isHtmlBody(.zentao, "<p>hi</p>"))
        XCTAssertFalse(isHtmlBody(.github, "<p>hi</p>"))
        XCTAssertFalse(isHtmlBody(.zentao, "plain text 1 < 2"))
    }

    // MARK: body renderers

    func testMarkdownBlocks() {
        let blocks = MarkdownText.blocks(for: "# Title\n\nHello **world**\n\n- a\n- b\n  - nested\n\n```\ncode\n```\n\n![cat](https://x.dev/c.png)\n\n> quote")
        XCTAssertEqual(blocks.count, 6)
        guard case .text(_, let level) = blocks[0] else { return XCTFail("heading") }
        XCTAssertEqual(level, 1)
        guard case .list(let ordered, _, let items) = blocks[2] else { return XCTFail("list") }
        XCTAssertFalse(ordered); XCTAssertEqual(items.count, 2)
        XCTAssertEqual(items[1].count, 2)   // "b" + nested list
        XCTAssertEqual(blocks[3], .code("code"))
        XCTAssertEqual(blocks[4], .image(url: "https://x.dev/c.png", alt: "cat", width: nil))
        guard case .quote = blocks[5] else { return XCTFail("quote") }
        XCTAssertTrue(MarkdownText.blocks(for: "  \n ").isEmpty)
    }

    func testMarkdownTableAndOrderedList() {
        let blocks = MarkdownBlocks.parse("| a | b |\n|---|---|\n| 1 | 2 |\n\n3. x\n4. y")
        guard case .table(let rows) = blocks[0] else { return XCTFail("table") }
        XCTAssertEqual(rows.count, 2); XCTAssertEqual(rows[0].map(\.head), [true, true]); XCTAssertEqual(rows[1].map(\.head), [false, false])
        XCTAssertEqual(rows[1][1].blocks, [.text(AttributedString("2"), level: 0)])
        guard case .list(true, let start, let items) = blocks[1] else { return XCTFail("ol") }
        XCTAssertEqual(start, 3); XCTAssertEqual(items.count, 2)
    }

    /// A video embedded in a description or a comment used to be dropped without a trace: it is a link to its file.
    func testAnEmbeddedVideoIsALinkToItsFile() {
        func link(_ html: String) -> (text: String, url: String?)? {
            for block in HtmlBlocks.parse(html) {
                if case .text(let s, _) = block, let url = s.runs.compactMap(\.link).first { return (String(s.characters), url.absoluteString) }
            }
            return nil
        }
        let video = link(#"<p>Steps</p><video controls src="https://z/zentao/file-read-9.mp4"></video>"#)
        XCTAssertEqual(video?.url, "https://z/zentao/file-read-9.mp4")
        XCTAssertEqual(video?.text, "\u{25B6} file-read-9.mp4")
        XCTAssertEqual(link(#"<video controls><source src="https://z/a%20b.mov" type="video/quicktime"></video>"#)?.text, "\u{25B6} a b.mov")
        // ZenTao's editor inserts media as an <embed>.
        XCTAssertEqual(link(#"<embed src="https://z/data/upload/1/clip.mp4" type="video/x-ms-asf-plugin" width="550" height="400" />"#)?.url,
                       "https://z/data/upload/1/clip.mp4")
        XCTAssertEqual(link(#"<embed src="https://z/data/upload/1/0911" type="video/mp4" />"#)?.url, "https://z/data/upload/1/0911")
        // Still left out: a player with nothing to play, and an embed that is no video or sound.
        XCTAssertNil(link("<video controls></video>"))
        XCTAssertNil(link(#"<embed src="https://z/widget.swf" type="application/x-shockwave-flash" />"#))
        XCTAssertNil(link(#"<iframe src="https://z/page"></iframe>"#))
    }

    func testHtmlBlocks() {
        let blocks = HtmlBlocks.parse("<p>Hello <b>there</b> <a href=\"https://a.dev\">link</a></p><ul><li>one</li><li>two</li></ul>"
            + "<p><img src=\"https://z/file-read-1.png\" width=\"320\"></p><table><tr><th>A</th></tr><tr><td>1</td></tr></table><pre>x\ny</pre>")
        XCTAssertEqual(blocks.count, 5)
        guard case .text(let s, _) = blocks[0] else { return XCTFail("text") }
        XCTAssertEqual(String(s.characters), "Hello there link")
        XCTAssertEqual(s.runs.compactMap(\.link).first?.absoluteString, "https://a.dev")
        guard case .list(false, _, let items) = blocks[1] else { return XCTFail("list") }
        XCTAssertEqual(items.count, 2)
        XCTAssertEqual(blocks[2], .image(url: "https://z/file-read-1.png", alt: "", width: 320))
        guard case .table(let r) = blocks[3] else { return XCTFail("table") }
        XCTAssertEqual(r.count, 2); XCTAssertEqual(r.map { $0.count }, [1, 1]); XCTAssertTrue(r[0][0].head)
        XCTAssertEqual(blocks[4], .code("x\ny"))
    }

    func testViewsInstantiate() {
        let theme = AppTheme()
        let views: [AnyView] = [
            AnyView(MarkdownText("# hi\n- a")), AnyView(HtmlText("<p>hi</p>")), AnyView(CodeBlock("x", fontSize: 12)),
            AnyView(AppSegmentedTabs([AppSegmentedTab(label: "All", active: true, count: 3) {}])),
            AnyView(LabelChips(["a", "b"], colors: ["a": "#ff0000"])),
            AnyView(AppDialogFrame(title: "T", onClose: {}) { Text("body") } actions: { Text("ok") }),
            AnyView(AppMenuPanel(entries: [AppMenuEntry(label: "x")], onSelected: { _ in })),
        ]
        for v in views { XCTAssertNotNil(NSHostingView(rootView: v.environment(\.appTheme, theme))) }
    }
}


// MARK: Link styling (markdown_text.dart `isPlainLink` / `underlineLinksOnHover`), unread badge, copy-link feedback

final class BodyLinkStyleTests: XCTestCase {
    private func linked(_ text: String, _ url: String) -> AttributedString {
        var a = AttributedString(text); a.link = URL(string: url); return a
    }

    func testDefaultStyleChangesNothing() {
        let style = BodyLinkStyle()
        XCTAssertFalse(style.isCustom)
        let text = linked("docs", "https://example.com")
        XCTAssertEqual(style.apply(to: text, hovered: false), text)
    }

    func testUnderlineOnHoverRestsWithoutAndUnderlinesWhenHovered() {
        let style = BodyLinkStyle(underlineOnHover: true)
        let text = linked("docs", "https://example.com")
        XCTAssertNil(style.apply(to: text, hovered: false).runs.first?.underlineStyle)
        XCTAssertEqual(style.apply(to: text, hovered: true).runs.first?.underlineStyle, .single)
    }

    func testPlainLinksOnlyAreExemptFromTheUnderline() {
        let style = BodyLinkStyle(isPlain: { $0.hasPrefix("mention:") })
        var text = linked("@ann", "mention:42")
        text.append(AttributedString(" and "))
        text.append(linked("docs", "https://example.com"))
        let resting = style.apply(to: text, hovered: false)
        let links = resting.runs.filter { $0.link != nil }
        XCTAssertEqual(links.count, 2)
        XCTAssertNil(links[0].underlineStyle, "a mention rests without an underline")
        XCTAssertEqual(links[1].underlineStyle, .single, "an ordinary link keeps its underline")
        XCTAssertEqual(style.apply(to: text, hovered: true).runs.first?.underlineStyle, .single)
    }

    func testTextWithoutLinksIsUntouched() {
        let style = BodyLinkStyle(underlineOnHover: true)
        let text = AttributedString("plain")
        XCTAssertEqual(style.apply(to: text, hovered: false), text)
    }
}

final class UnreadBadgeTests: XCTestCase {
    func testCountIsCappedAt99Plus() {
        XCTAssertEqual(UnreadBadge.label(for: 3), "3")
        XCTAssertEqual(UnreadBadge.label(for: 99), "99")
        XCTAssertEqual(UnreadBadge.label(for: 100), "99+")
    }

    func testCopyLinkFeedbackLastsAboutASecondAndAHalf() { XCTAssertEqual(CopyLinkFeedback.duration, 1.5, accuracy: 0.001) }
}

/// Bytes fetched for an inline image are drawn when they hold a picture, and only then.
@MainActor
final class InlineImageDecodeTests: XCTestCase {
    func testAPictureDecodesAndTextDoesNot() throws {
        let png = try XCTUnwrap(Data(base64Encoded:
            "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg=="))
        let image = try XCTUnwrap(decodeInlineImage(png))
        XCTAssertEqual(image.size, NSSize(width: 1, height: 1))
        XCTAssertNil(decodeInlineImage(Data("<html>login</html>".utf8)))
        XCTAssertNil(decodeInlineImage(Data()))
    }
}

/// The "Show FPS" badge's numbers.
final class FpsReadingTests: XCTestCase {
    func testASteadySecondReadsTheDisplaysRate() {
        let r = FpsReading(gaps: Array(repeating: 1.0 / 60, count: 60), frame: 1.0 / 60)
        XCTAssertEqual(r.fps, 60)
        XCTAssertEqual(r.worstMs, 17)
        XCTAssertEqual(r.grade, .smooth)
    }

    func testAHeldUpSecondReadsLowWithItsLongestFrame() {
        // 20 frames in the second, one of them held for 400 ms.
        let r = FpsReading(gaps: Array(repeating: 0.6 / 19, count: 19) + [0.4], frame: 1.0 / 60)
        XCTAssertEqual(r.fps, 20)
        XCTAssertEqual(r.worstMs, 400)
        XCTAssertEqual(r.grade, .slow)
    }

    func testAFewLateFramesAreUnevenAndA120HzDisplayIsJudgedByItsOwnRate() {
        XCTAssertEqual(FpsReading(gaps: Array(repeating: 1.0 / 60, count: 57) + [0.05], frame: 1.0 / 60).grade, .uneven)
        let pro = FpsReading(gaps: Array(repeating: 1.0 / 60, count: 60), frame: 1.0 / 120)
        XCTAssertEqual(pro.displayFps, 120)
        XCTAssertEqual(pro.grade, .uneven)   // 60 of 120
        XCTAssertEqual(FpsReading(gaps: [], frame: 0).fps, 0)
    }
}
