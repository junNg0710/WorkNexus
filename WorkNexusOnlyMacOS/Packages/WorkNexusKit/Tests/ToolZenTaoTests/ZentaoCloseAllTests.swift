/// Not in the Flutter app: a column's "Close all" picks what ZenTao lets be closed and asks before anything changes.
import CoreDomain
import SharedKit
import XCTest
@testable import ToolZenTao

@MainActor
final class ZentaoCloseAllTests: XCTestCase {
    private func task(_ key: String, _ status: String) -> Ticket {
        var t = boardTask(key, providerStatus: status, status: status == "done" ? .review : .inprogress, assignee: "cat", updated: Date())
        t.providerEntity = .zentaoTask(ZenTaoTaskEntity(execution: "e1", estimate: 1, left: 0, deadline: nil))
        return t
    }

    private func env(_ all: [Ticket]) async -> BoardsEnv {
        let env = BoardsEnv(section: ZentaoSection.tasks, tickets: all)
        env.pages.script = ["doing": all.filter { $0.providerStatus == "doing" }, "done": all.filter { $0.providerStatus == "done" }]
        env.state.openExecution(env.execution("e1", "Daily"))
        await env.wait { env.state.taskBoard.scoped.count == all.count }
        // The board opens on the tasks still open: Done / Verify is a click away in Filters.
        env.state.taskBoard.toggleZenTaoStatus(ZenTaoTaskColumn.doneVerify.name)
        return env
    }

    func testCloseAllPicksTheColumnsFinishedTasksAndAsksForTheCloseDialog() async {
        let env = await env([task("1", "done"), task("2", "done"), task("3", "doing")])
        XCTAssertEqual(env.state.closable(env.state.shownTickets(bugs: false)).map(\.externalKey).sorted(), ["1", "2"])
        await env.state.closeAll(taskColumn: .doneVerify)
        XCTAssertEqual(env.state.bulkTargets(bugs: false).map(\.externalKey).sorted(), ["1", "2"])
        XCTAssertEqual(env.state.bulkRequest, ZentaoBulkRequest(bugs: false, dialog: .close))
        XCTAssertFalse(env.state.taskBoard.isSelecting, "the pick is made for the dialog: picking mode stays off")
    }

    func testCloseAllReadsTheRestOfTheColumnBeforeItAsks() async {
        // One probe view tells the board's page size, so the column is two pages long whatever it is.
        let probe = BoardsEnv(section: ZentaoSection.tasks)
        probe.state.openExecution(probe.execution("e1"))
        await probe.wait { !probe.pages.calls.isEmpty }
        let limit = probe.pages.calls.first?.limit ?? 50

        let all = (1...(limit + 5)).map { task("\($0)", "done") }
        let env = BoardsEnv(section: ZentaoSection.tasks, tickets: all)
        env.pages.script = ["done": all]
        env.state.openExecution(env.execution("e1", "Daily"))
        await env.wait { env.state.taskStream(.doneVerify).started }
        env.state.taskBoard.toggleZenTaoStatus(ZenTaoTaskColumn.doneVerify.name)
        XCTAssertTrue(env.state.taskStream(.doneVerify).hasMore, "a page is still to read")

        await env.state.closeAll(taskColumn: .doneVerify)

        XCTAssertFalse(env.state.taskStream(.doneVerify).hasMore)
        XCTAssertEqual(env.state.bulkTargets(bugs: false).count, limit + 5, "all of the column, not the page on screen")
        XCTAssertEqual(env.state.bulkRequest, ZentaoBulkRequest(bugs: false, dialog: .close))
    }

    func testCloseAllDoesNotWaitForeverForTicketsTheBoardNeverGets() async {
        let known = [task("1", "done"), task("2", "done")]
        let env = await env(known)
        // The view names a task the store never delivers.
        await env.state.boardTakesIn(Set(known.map(\.id) + ["zt1:task:ghost"]), bugs: false)
        await env.state.closeAll(taskColumn: .doneVerify)
        XCTAssertEqual(env.state.bulkTargets(bugs: false).map(\.externalKey).sorted(), ["1", "2"])
    }

    func testCloseAllSettlesForWhatIsThereWhenTheRestCannotBeRead() async {
        let probe = BoardsEnv(section: ZentaoSection.tasks)
        probe.state.openExecution(probe.execution("e1"))
        await probe.wait { !probe.pages.calls.isEmpty }
        let limit = probe.pages.calls.first?.limit ?? 50

        let all = (1...(limit + 5)).map { task("\($0)", "done") }
        let env = BoardsEnv(section: ZentaoSection.tasks, tickets: all)
        env.pages.script = ["done": all]
        env.state.openExecution(env.execution("e1", "Daily"))
        await env.wait { env.state.taskStream(.doneVerify).started }
        env.state.taskBoard.toggleZenTaoStatus(ZenTaoTaskColumn.doneVerify.name)
        env.pages.failing = ["done"]

        await env.state.closeAll(taskColumn: .doneVerify)

        XCTAssertNotNil(env.state.taskStream(.doneVerify).failure)
        XCTAssertEqual(env.state.bulkTargets(bugs: false).count, limit, "the page that was read; the dialog says how many")
        XCTAssertLessThan(env.pages.calls.filter { $0.browseType == "done" }.count, 5, "it does not keep asking a view that fails")
    }

    func testCloseAllOnABugColumnPicksTheResolvedBugsOfThatColumnOnly() async {
        let fixed = [boardBug("1", providerStatus: "resolved", status: .review, resolution: "fixed"),
                     boardBug("2", providerStatus: "resolved", status: .review, resolution: "fixed")]
        let postponed = boardBug("3", providerStatus: "resolved", status: .review, resolution: "postponed")
        let active = boardBug("4")
        let all = fixed + [postponed, active]
        let env = BoardsEnv(section: ZentaoSection.bugs, tickets: all)
        env.pages.script = ["toclosed": fixed + [postponed], "unresolved": [active]]
        env.state.openProduct(env.product())
        await env.wait { env.state.bugBoard.scoped.count == all.count }
        // The board opens on the bugs still to fix: the resolved ones show once the status filter lets them.
        env.state.bugBoard.clearFacet(.status)

        await env.state.closeAll(bugColumn: .confirmedToFix)
        XCTAssertNil(env.state.bulkRequest, "a bug still to fix cannot be closed")
        XCTAssertTrue(env.state.bugBoard.selectedIds.isEmpty)

        await env.state.closeAll(bugColumn: .resolvedVerify)
        XCTAssertEqual(env.state.bulkTargets(bugs: true).map(\.externalKey).sorted(), ["1", "2"], "the postponed one sits in its own column")
        XCTAssertEqual(env.state.bulkRequest, ZentaoBulkRequest(bugs: true, dialog: .close))
    }

    func testCloseAllWithAModulePickedClosesThatModulesTasksOnly() async {
        func inModule(_ key: String, _ module: String) -> Ticket {
            var t = task(key, "done")
            t.providerEntity = .zentaoTask(ZenTaoTaskEntity(execution: "e1", module: module, estimate: 1, left: 0))
            return t
        }
        let all = [inModule("1", "7"), inModule("2", "7"), inModule("3", "9")]
        let env = BoardsEnv(section: ZentaoSection.tasks, tickets: all)
        env.pages.script = ["done": all]
        env.state.openExecution(env.execution("e1", "Daily"))
        env.state.moduleNames["t:zt1:e1"] = .loaded([ZentaoModulePath(id: "7", path: "Cat"), ZentaoModulePath(id: "9", path: "Dog")])
        await env.wait { env.state.taskBoard.scoped.count == all.count }
        env.state.taskBoard.toggleZenTaoStatus(ZenTaoTaskColumn.doneVerify.name)
        env.state.taskBoard.selectModule("7")
        await env.wait { env.state.taskModuleStreams.views[.doneVerify]?.started == true }

        await env.state.closeAll(taskColumn: .doneVerify)

        XCTAssertEqual(env.state.bulkTargets(bugs: false).map(\.externalKey).sorted(), ["1", "2"], "the other member's tasks are left alone")
    }

    func testCloseAllOnAColumnWithNothingToCloseAsksNothing() async {
        let env = await env([task("1", "done"), task("3", "doing")])
        await env.state.closeAll(taskColumn: .inProgress)
        XCTAssertTrue(env.state.taskBoard.selectedIds.isEmpty)
        XCTAssertNil(env.state.bulkRequest)
    }
}
