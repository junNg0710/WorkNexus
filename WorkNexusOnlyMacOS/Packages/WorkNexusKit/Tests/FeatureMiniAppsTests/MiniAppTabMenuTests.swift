import XCTest
@testable import FeatureMiniApps

/// What the context menu of a tab does.
@MainActor
final class MiniAppTabMenuTests: XCTestCase {
    /// An app on four tabs, `/0` to `/3`, the last in front.
    private func fourTabs(_ h: Harness) async -> MiniAppTabsModel {
        let a = app("a", "https://a.io/0")
        await h.seed([a])
        h.model.show("a")
        let t = h.model.tabsModel(for: a)
        for i in 1...3 { t.newTab(url: "https://a.io/\(i)") }
        return t
    }

    private func pages(_ t: MiniAppTabsModel) -> [String] { t.tabs.map { URL(string: $0.address)?.lastPathComponent ?? "" } }

    func testADuplicateOpensThePageTheTabIsOnRightAfterIt() async throws {
        let h = try await Harness(), t = await fourTabs(h)
        t.tabs[1].onVisited(URL(string: "https://a.io/moved")!, canGoBack: true, canGoForward: false)
        let copy = try XCTUnwrap(t.duplicate(t.tabs[1].id))
        XCTAssertEqual(pages(t), ["0", "moved", "moved", "2", "3"])
        XCTAssertEqual(t.selected.id, copy.id); XCTAssertEqual(t.tabs[2].id, copy.id)
        XCTAssertNil(t.duplicate(UUID()))
    }

    func testNoDuplicateAtTheLimit() async throws {
        let h = try await Harness(), t = await fourTabs(h)
        while t.canOpenTab { t.newTab(url: "https://a.io/x") }
        XCTAssertNil(t.duplicate(t.tabs[0].id)); XCTAssertEqual(t.tabs.count, MiniAppTabsModel.maxTabs)
    }

    func testClosingTheOthersLeavesTheTabInFront() async throws {
        let h = try await Harness(), t = await fourTabs(h)
        let kept = t.tabs[1]
        t.closeOthers(UUID()); XCTAssertEqual(t.tabs.count, 4, "an unknown tab closes nothing")
        t.closeOthers(kept.id)
        XCTAssertEqual(t.tabs.map(\.id), [kept.id]); XCTAssertEqual(t.selected.id, kept.id)
        XCTAssertTrue(kept.persistsLastUrl, "the app reopens on it")
    }

    func testClosingTheTabsAfterOneKeepsThoseBeforeAndTheSelectionWhenItStays() async throws {
        let h = try await Harness(), t = await fourTabs(h)
        XCTAssertTrue(t.hasTabsAfter(t.tabs[1].id)); XCTAssertFalse(t.hasTabsAfter(t.tabs[3].id)); XCTAssertFalse(t.hasTabsAfter(UUID()))
        t.select(t.tabs[0].id)
        t.closeAfter(t.tabs[2].id)
        XCTAssertEqual(pages(t), ["0", "1", "2"]); XCTAssertEqual(t.selected.id, t.tabs[0].id)
        t.select(t.tabs[2].id)
        t.closeAfter(t.tabs[0].id)
        XCTAssertEqual(pages(t), ["0"]); XCTAssertEqual(t.selected.id, t.tabs[0].id)
        t.closeAfter(t.tabs[0].id); XCTAssertEqual(pages(t), ["0"])
    }

    /// A tab kept from the last run has no page until it is shown: closing it with the others must not load it first.
    func testTabsNotShownYetAreClosedWithoutLoadingThem() async throws {
        let h = try await Harness()
        await h.seed([app("a", "https://a.io")])
        let t = MiniAppTabsModel(appId: "a", restoring: ["https://a.io/0", "https://a.io/1", "https://a.io/2"], selected: 2, apps: h.model.services.apps)
        let middle = t.tabs[1]
        t.closeOthers(t.tabs[0].id)
        XCTAssertFalse(middle.activated); XCTAssertTrue(t.selected.activated); XCTAssertEqual(pages(t), ["0"])
    }

    func testClosedTabsComeBackWhereTheyWere() async throws {
        let h = try await Harness(), t = await fourTabs(h)
        XCTAssertNil(t.reopenClosed(), "none was closed")
        t.close(t.tabs[1].id)
        XCTAssertEqual(pages(t), ["0", "2", "3"])
        let back = try XCTUnwrap(t.reopenClosed())
        XCTAssertEqual(pages(t), ["0", "1", "2", "3"]); XCTAssertEqual(t.selected.id, back.id)
        t.closeOthers(t.tabs[2].id)
        XCTAssertEqual(pages(t), ["2"])
        while t.reopenClosed() != nil {}
        XCTAssertEqual(pages(t), ["0", "1", "2", "3"], "closed together, each finds its place again")
        XCTAssertTrue(t.closed.isEmpty)
    }

    func testAClosedTabWaitsForRoomAndATabThePageClosedIsNotKept() async throws {
        let h = try await Harness(), t = await fourTabs(h)
        t.close(t.tabs[3].id, reopenable: false)
        XCTAssertTrue(t.closed.isEmpty)
        t.close(t.tabs[2].id)
        while t.canOpenTab { t.newTab(url: "https://a.io/x") }
        XCTAssertNil(t.reopenClosed()); XCTAssertEqual(t.closed.count, 1, "still there once a tab is closed")
    }

    func testAMarkdownLinkStaysOneLinkWhateverTheTitle() {
        XCTAssertEqual(MiniAppTabCopy.markdownLink(title: "fix: [Wallet App] toast", url: "https://a.io/1"),
                       #"[fix: \[Wallet App\] toast](https://a.io/1)"#)
        XCTAssertEqual(MiniAppTabCopy.markdownLink(title: "", url: "https://a.io/1"), "[https://a.io/1](https://a.io/1)")
        XCTAssertEqual(MiniAppTabCopy.markdownLink(title: "a", url: "https://a.io/x_(y)"), "[a](https://a.io/x_%28y%29)")
    }
}
