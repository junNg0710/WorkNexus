import AppKit
import CoreDomain
import WebKit
import XCTest
@testable import FeatureMiniApps

/// A page finder that only notes what it is asked.
@MainActor
private final class FixtureFinder: MiniAppPageFinder {
    var onResult: ((String, MiniAppFindResult) -> Void)?
    var asked: [String] = []
    func find(_ text: String, backwards: Bool, fresh: Bool) { asked.append("\(text) \(backwards ? "back" : "next")\(fresh ? " fresh" : "")") }
    func clear() { asked.append("clear") }
    func end() { asked.append("end") }
}

/// Find in a mini app's page (⌘F): the keys, the bar's state, and the search in a real WKWebView (local HTML, no network).
@MainActor
final class MiniAppFindTests: XCTestCase {
    func testTheFindKeys() {
        XCTAssertEqual(miniAppShortcut(keyCode: 3, characters: "f", modifiers: .command), .find)
        XCTAssertEqual(miniAppShortcut(keyCode: 5, characters: "g", modifiers: .command), .findNext)
        XCTAssertEqual(miniAppShortcut(keyCode: 5, characters: "g", modifiers: [.command, .shift]), .findPrevious)
        XCTAssertNil(miniAppShortcut(keyCode: 3, characters: "f", modifiers: []), "a plain F is typed into the page")
        // The key is the app's "find" command, so another one chosen in Settings opens the bar instead.
        var shortcuts = AppShortcuts()
        shortcuts.assign(KeyShortcut(keyCode: 3, label: "F", modifiers: [.command, .option]), to: .find)
        XCTAssertEqual(miniAppShortcut(keyCode: 3, characters: "f", modifiers: [.command, .option], bindings: shortcuts.resolved), .find)
        XCTAssertNil(miniAppShortcut(keyCode: 3, characters: "f", modifiers: .command, bindings: shortcuts.resolved))
    }

    func testTheBarSearchesAsTypedAndStepsThroughResults() {
        let find = MiniAppFindModel(), finder = FixtureFinder()
        find.bind(finder)
        XCTAssertFalse(find.step(), "⌘G with no bar open is the page's key")
        find.search("apple")
        XCTAssertEqual(finder.asked, [], "nothing is searched with the bar closed")

        find.show()
        XCTAssertTrue(find.isOpen); XCTAssertEqual(find.focusRequests, 1)
        find.search("apple")
        find.search("apple")
        XCTAssertEqual(finder.asked, ["apple next fresh"], "the same text is not searched twice")
        finder.onResult?("apple", .found(index: 1, count: 19))
        XCTAssertEqual(find.result, .found(index: 1, count: 19))
        XCTAssertTrue(find.step()); XCTAssertTrue(find.step(backwards: true))
        XCTAssertEqual(finder.asked.suffix(2), ["apple next", "apple back"])

        find.search("apples")
        finder.onResult?("apple", .found(index: 2, count: 19))
        XCTAssertEqual(find.result, .found(index: 1, count: 19), "an answer for a text typed over since is not shown")
        finder.onResult?("apples", .notFound)
        XCTAssertEqual(find.result, .notFound)

        find.search("")
        XCTAssertEqual(finder.asked.last, "clear"); XCTAssertEqual(find.result, MiniAppFindResult.none)
        XCTAssertTrue(find.step(), "⌘G stays the bar's while it is open, even with nothing to look for")
        XCTAssertEqual(finder.asked.last, "clear")
    }

    func testClosingEndsTheSearchAndOpeningAgainMarksTheLastOne() {
        let find = MiniAppFindModel(), finder = FixtureFinder()
        find.bind(finder)
        find.show(); find.search("apple")
        finder.onResult?("apple", .found(index: 3, count: 4))
        find.show()
        XCTAssertEqual(find.focusRequests, 2, "⌘F with the bar open asks for the keys again")
        XCTAssertEqual(finder.asked, ["apple next fresh"], "and searches nothing")

        find.close()
        XCTAssertFalse(find.isOpen); XCTAssertEqual(find.result, MiniAppFindResult.none); XCTAssertEqual(finder.asked.last, "end")
        finder.onResult?("apple", .found(index: 1, count: 4))
        XCTAssertEqual(find.result, MiniAppFindResult.none, "a late answer does not show in a closed bar")
        find.close()
        XCTAssertEqual(finder.asked.filter { $0 == "end" }.count, 1)

        find.show()
        XCTAssertEqual(find.query, "apple"); XCTAssertEqual(finder.asked.last, "apple next fresh")
        finder.onResult?("apple", .found(index: 1, count: 4))
        find.pageChanged()
        XCTAssertEqual(find.result, MiniAppFindResult.none, "what was found is not on the page it went to")
        XCTAssertTrue(find.isOpen)
    }

    func testWhatTheBarSaysBesideTheField() {
        XCTAssertEqual(MiniAppFindBar.count(.none), "")
        XCTAssertEqual(MiniAppFindBar.count(.found(index: 3, count: 19)), "3 of 19")
        XCTAssertEqual(MiniAppFindBar.count(.found(index: nil, count: nil)), "", "a page that cannot count says nothing")
        XCTAssertFalse(MiniAppFindBar.count(.notFound).isEmpty)
    }

    // MARK: A real page

    private let page = "<html><body><p>apple1 x</p><p>Apple2 pies</p><p style='margin-top:2000px'>apple3 trees</p><p>apple4</p></body></html>"

    private func load(_ html: String) async throws -> (WKWebView, NSWindow) {
        let window = NSWindow(contentRect: NSRect(x: -3000, y: 0, width: 600, height: 400), styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let web = WKWebView(frame: NSRect(x: 0, y: 0, width: 600, height: 400))
        window.contentView = web
        web.loadHTMLString(html, baseURL: nil)
        for _ in 0..<500 where web.isLoading { try await Task.sleep(for: .milliseconds(10)) }
        if web.isLoading { throw XCTSkip("WebKit did not load a page in this environment") }
        return (web, window)
    }

    /// The paragraph the selection is in and how far the page is scrolled.
    private func marked(_ web: WKWebView) async throws -> String {
        let script = "(()=>{const s=getSelection();return (s.rangeCount&&!s.isCollapsed?s.getRangeAt(0).startContainer.textContent:'-')+'|'+(scrollY>0?'down':'top')})()"
        return (try await web.evaluateJavaScript(script) as? String) ?? ""
    }

    /// Asks `finder` and waits for its answer.
    private func ask(_ finder: WKPageFinder, _ text: String, backwards: Bool = false, fresh: Bool = false) async throws -> MiniAppFindResult {
        var answer: MiniAppFindResult?
        finder.onResult = { _, result in answer = result }
        finder.find(text, backwards: backwards, fresh: fresh)
        for _ in 0..<200 where answer == nil { try await Task.sleep(for: .milliseconds(10)) }
        return try XCTUnwrap(answer, "no answer for '\(text)'")
    }

    func testEachStepGoesToTheNextResultRoundThePageAndCountsThem() async throws {
        let (web, window) = try await load(page)
        defer { window.close() }
        let finder = WKPageFinder(web: web)
        guard finder.counts else { throw XCTSkip("this WebKit has no counting find") }
        var seen: [String] = []
        for step in 0..<5 {
            let result = try await ask(finder, "apple", fresh: step == 0)
            XCTAssertEqual(result, .found(index: step % 4 + 1, count: 4))
            seen.append(try await marked(web))
        }
        XCTAssertEqual(seen, ["apple1 x|top", "Apple2 pies|top", "apple3 trees|down", "apple4|down", "apple1 x|top"],
                       "whatever the case of the letters, scrolled to, and round to the first after the last")
        let back = try await ask(finder, "apple", backwards: true)
        XCTAssertEqual(back, .found(index: 4, count: 4))
        let last = try await marked(web)
        XCTAssertEqual(last, "apple4|down")
        let none = try await ask(finder, "zebra")
        XCTAssertEqual(none, .notFound)
    }

    /// Typing on must not jump to the next result at each letter.
    func testTypingOnKeepsTheResultItIsOn() async throws {
        let (web, window) = try await load(page)
        defer { window.close() }
        let finder = WKPageFinder(web: web)
        _ = try await ask(finder, "a", fresh: true)
        _ = try await ask(finder, "app", fresh: true)
        let first = try await marked(web)
        XCTAssertEqual(first, "apple1 x|top")
        _ = try await ask(finder, "app")
        let stepped = try await marked(web)
        XCTAssertEqual(stepped, "Apple2 pies|top")
        _ = try await ask(finder, "apple", fresh: true)
        _ = try await ask(finder, "apple", fresh: true)
        let second = try await marked(web)
        XCTAssertEqual(second, "Apple2 pies|top", "a longer text, and the same search again, stay where they are")
        _ = try await ask(finder, "apple2 p", fresh: true)
        let longer = try await marked(web)
        XCTAssertEqual(longer, "Apple2 pies|top")
    }

    /// Without Safari's calls the public one still finds and steps; it only cannot count.
    func testThePublicSearchFindsWithoutCounting() async throws {
        let (web, window) = try await load(page)
        defer { window.close() }
        let finder = WKPageFinder(web: web, publicOnly: true)
        XCTAssertFalse(finder.counts)
        let first = try await ask(finder, "apple", fresh: true)
        XCTAssertEqual(first, .found(index: nil, count: nil))
        _ = try await ask(finder, "apple")
        let second = try await marked(web)
        XCTAssertEqual(second, "Apple2 pies|top")
        let none = try await ask(finder, "zebra")
        XCTAssertEqual(none, .notFound)
        // The bar's field had the keys; the page has them back once the search is over.
        window.makeFirstResponder(nil)
        finder.clear(); finder.end()
        XCTAssertTrue(window.firstResponder === web)
    }

    /// A tab's web view comes with its find bar wired to it.
    func testATabsPageIsSearchedThroughItsFindBar() async throws {
        let h = try await Harness()
        let a = app("a", "https://intranet.example.com")
        await h.seed([a])
        let browser = h.model.browserModel(for: a)
        let parts = MiniAppWebParts.make(app: a, model: h.model, browser: browser, loadInitialPage: false)
        parts.web.frame = NSRect(x: 0, y: 0, width: 600, height: 400)
        parts.web.loadHTMLString(page, baseURL: URL(string: a.url))
        for _ in 0..<500 where parts.web.isLoading { try await Task.sleep(for: .milliseconds(10)) }
        if parts.web.isLoading { throw XCTSkip("WebKit did not load a page in this environment") }
        browser.find.show()
        browser.find.search("pies")
        for _ in 0..<200 where browser.find.result == .none { try await Task.sleep(for: .milliseconds(10)) }
        if case .found = browser.find.result {} else { XCTFail("not found: \(browser.find.result)") }
        browser.onLoadStart()
        XCTAssertEqual(browser.find.result, MiniAppFindResult.none)
    }
}
