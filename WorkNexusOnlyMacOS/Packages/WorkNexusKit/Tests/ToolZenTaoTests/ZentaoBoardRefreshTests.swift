import CoreDomain
import SharedKit
import XCTest
@testable import ToolZenTao

/// Not in the Flutter app. A board read again shows what ZenTao holds now: a ticket that left a view leaves the board,
/// the Refresh button reads the board where it stands, a read that failed is told, and "Load all" goes past its cap.
@MainActor
final class ZentaoBoardRefreshTests: XCTestCase {
    private func bugs(_ n: Int) -> [Ticket] { (1...n).map { boardBug("\($0)") } }
    private func tasks(_ range: ClosedRange<Int>) -> [Ticket] { range.map { boardTask("\($0)") } }

    /// A product's bug board with `count` unresolved bugs and its first two pages read.
    private func deepBugBoard(_ count: Int = 120) async -> (BoardsEnv, [Ticket]) {
        let env = BoardsEnv()
        let all = bugs(count)
        env.pages.script = ["unresolved": all]
        env.state.openProduct(env.product())
        env.state.bugBoard.clearAll()
        await env.wait { ZentaoUIState.openingBugStreams(related: false).allSatisfy { env.state.bugStreams.views[$0]?.started == true } }
        await env.state.bugStreams.loadMore(.unresolved, visible: 50)
        XCTAssertEqual(env.state.bugStreams.views[.unresolved]?.ids.count, 100)
        return (env, all)
    }

    private func unresolvedCalls(_ env: BoardsEnv, after: Int) -> [String] {
        env.pages.calls.dropFirst(after).filter { $0.browseType == "unresolved" }.map { "\($0.page)x\($0.limit)" }
    }

    // MARK: A ticket that left a view

    /// Bug 70 sits on the second page read. Resolved on the web, it is no longer unresolved: the first page does not
    /// show that, the view's total does, and the pages read are read again as one request.
    func testABugThatLeftAViewBelowItsFirstPageLeavesTheBoardOnTheNextRefresh() async {
        let (env, all) = await deepBugBoard()
        let gone = all[69]
        env.pages.script = ["unresolved": all.filter { $0.id != gone.id }]
        let before = env.pages.calls.count
        await env.state.refreshShownBoards()
        let view = env.state.bugStreams.views[.unresolved]
        XCTAssertFalse(view?.ids.contains(gone.id) ?? true, "the bug resolved elsewhere left the view")
        XCTAssertEqual(view?.ids.count, 100, "and the next one took its place among the hundred read")
        XCTAssertEqual(view?.total, 119)
        XCTAssertEqual(view?.page, 2, "the board keeps its place")
        XCTAssertEqual(unresolvedCalls(env, after: before), ["1x50", "1x100"], "the first page, then the two pages as one read")
        XCTAssertEqual(env.state.boardRead(bugs: true)?.failed, false)

        // Nothing changed since: the first page alone is read.
        let quiet = env.pages.calls.count
        await env.state.refreshShownBoards()
        XCTAssertEqual(unresolvedCalls(env, after: quiet), ["1x50"])
    }

    /// A view read to its end in one page is what the refresh's own read holds: no second request.
    func testATaskThatLeftAShortViewLeavesItsColumnWithOneRequest() async {
        let env = BoardsEnv(section: ZentaoSection.tasks)
        let waiting = tasks(1...3)
        env.pages.script = ["wait": waiting]
        env.state.openExecution(env.execution())
        await env.wait { env.state.taskStreams.views.values.allSatisfy(\.started) }
        XCTAssertEqual(env.state.taskStreams.views[.notStarted]?.ids, Set(waiting.map(\.id)))
        // Task 2 is started by someone else: it is in the doing view now.
        env.pages.script = ["wait": [waiting[0], waiting[2]], "doing": [waiting[1]]]
        let before = env.pages.calls.count
        await env.state.refreshShownBoards()
        XCTAssertEqual(env.state.taskStreams.views[.notStarted]?.ids, [waiting[0].id, waiting[2].id])
        XCTAssertEqual(env.state.taskStreams.views[.inProgress]?.ids, [waiting[1].id])
        XCTAssertEqual(env.state.taskStreams.views[.notStarted]?.total, 2)
        XCTAssertEqual(env.pages.calls.dropFirst(before).filter { $0.browseType == "wait" }.count, 1)
    }

    // MARK: The Refresh button

    /// One bug left and another came, below the first page: the total says nothing, so only reading every loaded
    /// page shows it. That is the button's read, and the board is never emptied for it.
    func testTheRefreshButtonReadsEveryLoadedPageAndKeepsTheBoardInPlace() async {
        let (env, all) = await deepBugBoard()
        let gone = all[69], came = boardBug("900")
        var now = all.filter { $0.id != gone.id }
        now.insert(came, at: 80)
        env.pages.script = ["unresolved": now]

        await env.state.refreshShownBoards()
        XCTAssertTrue(env.state.bugStreams.views[.unresolved]?.ids.contains(gone.id) ?? false, "a refresh by itself cannot see the swap")

        let before = env.pages.calls.count
        env.state.refreshByHand(bugs: true)
        XCTAssertTrue(env.state.isRefreshing(bugs: true))
        XCTAssertEqual(env.state.bugStreams.views[.unresolved]?.ids.count, 100, "the cards stay while the board is read")
        await env.wait { !env.state.isRefreshing(bugs: true) }
        let view = env.state.bugStreams.views[.unresolved]
        XCTAssertFalse(view?.ids.contains(gone.id) ?? true)
        XCTAssertTrue(view?.ids.contains(came.id) ?? false)
        XCTAssertEqual(view?.ids.count, 100); XCTAssertEqual(view?.page, 2); XCTAssertEqual(view?.hasMore, true)
        XCTAssertEqual(unresolvedCalls(env, after: before), ["1x100"], "one request for the two pages")
    }

    func testTheRefreshButtonTriesAFailedViewAgainAndStartsOverABoardThatNeverLoaded() async {
        let env = BoardsEnv()
        env.pages.script = ["unresolved": bugs(3)]
        env.pages.failing = ["toclosed"]
        env.state.openProduct(env.product())
        await env.wait { env.state.bugStreams.views[.toClose]?.failure != nil && env.state.bugStreams.views[.unresolved]?.started == true }
        env.pages.failing = []
        env.state.refreshByHand(bugs: true)
        await env.wait { !env.state.isRefreshing(bugs: true) }
        XCTAssertNil(env.state.bugStreams.views[.toClose]?.failure)
        XCTAssertEqual(env.state.bugStreams.views[.toClose]?.started, true)
        XCTAssertEqual(env.state.boardRead(bugs: true)?.failed, false)

        // Nothing of the board could be read: the button starts it over.
        let down = BoardsEnv()
        down.pages.failing = ["unconfirmed", "unresolved", "toclosed"]
        down.state.openProduct(down.product())
        await down.wait { down.state.bugSlice.failure != nil }
        down.pages.failing = []
        down.state.refreshByHand(bugs: true)
        await down.wait { down.state.bugSlice.value != nil }
        XCTAssertNotNil(down.state.bugSlice.value)
    }

    /// Three bugs closed in bulk from the board: it is read again at once, not at its next turn two minutes later.
    func testABulkChangeReadsTheBoardAgainAtOnce() async {
        let (env, all) = await deepBugBoard()
        env.pages.script = ["unresolved": Array(all.dropFirst(3))]
        env.state.refreshAfterBulk(bugs: true)
        await env.wait { env.state.bugStreams.views[.unresolved]?.total == 117 }
        let view = env.state.bugStreams.views[.unresolved]
        XCTAssertEqual(view?.total, 117)
        XCTAssertTrue(Set(all.prefix(3).map(\.id)).isDisjoint(with: view?.ids ?? []), "the closed bugs left the view")
    }

    // MARK: A read that failed

    func testAReadThatFailedIsToldUntilTheNextOneThatWorks() async {
        let (env, _) = await deepBugBoard()
        let opened = env.state.boardRead(bugs: true)
        XCTAssertEqual(opened?.failed, false)
        let held = env.state.bugStreams.views[.unresolved]

        env.pages.failing = ["unresolved"]
        await env.state.refreshShownBoards()
        XCTAssertEqual(env.state.boardRead(bugs: true)?.failed, true)
        XCTAssertEqual(env.state.boardRead(bugs: true)?.at, opened?.at, "the board is as old as its last good read")
        XCTAssertEqual(env.state.bugStreams.views[.unresolved], held, "what was read stays on screen")

        env.pages.failing = []
        await env.state.refreshShownBoards()
        XCTAssertEqual(env.state.boardRead(bugs: true)?.failed, false)
        XCTAssertNil(env.state.boardRead(bugs: false), "the Tasks board was never opened")
    }

    func testTheRefreshButtonSaysWhenTheBoardWasReadAndWhenItCouldNotBe() {
        let at = Date(timeIntervalSince1970: 1_800_000_000)
        XCTAssertNil(ZentaoBoardToolbar.readNote(nil))
        let read = ZentaoBoardToolbar.readNote(ZentaoBoardRead(at: at)), failed = ZentaoBoardToolbar.readNote(ZentaoBoardRead(at: at, failed: true))
        let time = at.formatted(date: .omitted, time: .shortened)
        XCTAssertTrue(read?.contains(time) ?? false); XCTAssertTrue(failed?.contains(time) ?? false)
        XCTAssertNotEqual(read, failed)
    }

    // MARK: Load all

    /// A view longer than the cap: the button reads on past it each time it is pressed, to the view's end.
    func testLoadAllReadsOnPastItsCapWhenAskedAgain() async {
        let env = BoardsEnv(section: ZentaoSection.tasks)
        env.pages.script = ["wait": tasks(1...620)]
        env.state.openExecution(env.execution())
        env.state.taskBoard.clearAll()
        await env.wait { env.state.taskStreams.views.values.allSatisfy(\.started) }
        env.state.loadEverything(bugs: false)
        await env.wait { !env.state.loadingEverything.contains("tasks") }
        XCTAssertEqual(env.state.taskStreams.views[.notStarted]?.ids.count, ZentaoUIState.leaderLoadCap)
        XCTAssertTrue(env.state.leaderCoverage(bugs: false).more)

        env.state.loadEverything(bugs: false, further: true)
        await env.wait { !env.state.loadingEverything.contains("tasks") }
        XCTAssertEqual(env.state.taskStreams.views[.notStarted]?.ids.count, 620)
        XCTAssertFalse(env.state.leaderCoverage(bugs: false).more)
    }
}
