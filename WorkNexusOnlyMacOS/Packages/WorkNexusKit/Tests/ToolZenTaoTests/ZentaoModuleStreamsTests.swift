/// Not in the Flutter app: one module picked on a board is read from ZenTao as that module's own views.
import CoreDomain
import SharedKit
import XCTest
@testable import ToolZenTao

/// A ZenTao that remembers, as its session does, the status view last opened: `bymodule` answers in that status.
private final class ModuleViewServer: @unchecked Sendable {
    private let lock = NSLock()
    private var taskStatus = "unclosed", bugStatus = "unclosed"
    /// Statuses to answer a `bymodule` view with instead of the session's, one per request (something else moved it).
    var strays: [String] = []
    /// Milliseconds each reply takes, so requests sent together overlap.
    var delay: UInt32 = 0

    private(set) lazy var stub = StubServer { [unowned self] req in .tokenOr(req) { self.answer(req.path) } }
    var paths: [String] { stub.requests.map(\.path).filter { $0.contains("execution-task-") || $0.contains("bug-browse-") }
        .map { String($0.split(separator: "/").last ?? "") } }

    private func answer(_ path: String) -> StubResponse {
        if delay > 0 { usleep(delay * 1000) }
        let name = String(path.split(separator: "/").last ?? "")
        let parts = name.replacingOccurrences(of: ".json", with: "").split(separator: "-").map(String.init)
        let bugs = name.hasPrefix("bug-browse-")
        // execution-task-{exec}-{view}-{param}-...   bug-browse-{product}-{branch}-{view}-{param}-...
        let view = parts[bugs ? 4 : 3], param = parts[bugs ? 5 : 4]
        let status: String = lock.withLock {
            if view == "bymodule" { return strays.isEmpty ? (bugs ? bugStatus : taskStatus) : strays.removeFirst() }
            if bugs { bugStatus = view } else { taskStatus = view }
            return view
        }
        let raw = ["unresolved": "active", "unconfirmed": "active", "toclosed": "resolved"][status] ?? status
        let one: JSON = ["id": 100 + (Int(param) ?? 0), "name": "\(status) of \(param)", "title": "\(status) of \(param)", "status": raw, "module": param]
        return .json(wrapped([bugs ? "bugs" : "tasks": [one], "pager": ["recTotal": 1] as JSON]))
    }
}

/// What goes to ZenTao for a module's view: the status view first (the session remembers it), then `bymodule`.
final class ZenTaoModuleViewRequestTests: XCTestCase {
    func testATaskViewOfAModuleOpensTheStatusViewThenTheModuleView() async throws {
        let server = ModuleViewServer()
        let adapter = makeAdapter(server.stub)
        let page = try await adapter.listExecutionTasksPage(executionId: "12", browseType: "done", module: "7", page: 2, limit: 50,
                                                            sort: .newest, cancel: nil).get()
        XCTAssertEqual(server.paths, ["execution-task-12-done-0-id_desc-0-1-1.json", "execution-task-12-bymodule-7-id_desc-0-50-2.json"],
                       "one record of the status view is enough to set the session; the page is the module view's")
        XCTAssertEqual(page.tickets.map(\.providerStatus), ["done"])
        XCTAssertEqual(page.total, 1)
    }

    func testABugViewOfAModuleOpensTheStatusViewThenTheModuleView() async throws {
        let server = ModuleViewServer()
        let adapter = makeAdapter(server.stub)
        let page = try await adapter.listProductBugsPage(productId: "5", browseType: "toclosed", module: "9", page: 1, limit: 50,
                                                         sort: .newest, cancel: nil).get()
        XCTAssertEqual(server.paths, ["bug-browse-5-0-toclosed-0-id_desc-0-1-1.json", "bug-browse-5-0-bymodule-9-id_desc-0-50-1.json"])
        XCTAssertEqual(page.tickets.map(\.providerStatus), ["resolved"])
    }

    func testTheNextPageOfTheSameViewDoesNotSetTheStatusAgain() async throws {
        let server = ModuleViewServer()
        let adapter = makeAdapter(server.stub)
        for page in 1...3 {
            _ = try await adapter.listExecutionTasksPage(executionId: "12", browseType: "wait", module: "7", page: page, limit: 50,
                                                         sort: .newest, cancel: nil).get()
        }
        XCTAssertEqual(server.paths.filter { $0.contains("-wait-") }.count, 1)
        XCTAssertEqual(server.paths.filter { $0.contains("-bymodule-") }.count, 3)
        // Another status, or a plain view in between, and the session is set again.
        _ = try await adapter.listExecutionTasksPage(executionId: "12", browseType: "doing", module: "7", page: 1, limit: 50, sort: .newest, cancel: nil).get()
        _ = try await adapter.listExecutionTasksPage(executionId: "12", browseType: "done", page: 1, limit: 50, sort: .newest, cancel: nil).get()
        let again = try await adapter.listExecutionTasksPage(executionId: "12", browseType: "doing", module: "7", page: 2, limit: 50,
                                                             sort: .newest, cancel: nil).get()
        XCTAssertEqual(Array(server.paths.suffix(5)), [
            "execution-task-12-doing-0-id_desc-0-1-1.json", "execution-task-12-bymodule-7-id_desc-0-50-1.json",
            "execution-task-12-done-0-id_desc-0-50-1.json",
            "execution-task-12-doing-0-id_desc-0-1-1.json", "execution-task-12-bymodule-7-id_desc-0-50-2.json",
        ])
        XCTAssertEqual(again.tickets.map(\.providerStatus), ["doing"], "not the Done view the plain read left the session on")
    }

    func testAViewOfEveryModuleIsOneRequestAsBefore() async throws {
        let server = ModuleViewServer()
        let adapter = makeAdapter(server.stub)
        _ = try await adapter.listExecutionTasksPage(executionId: "12", browseType: "wait", page: 1, limit: 50, sort: .newest, cancel: nil).get()
        // No module, "no module" (0) and anything that is not a number: the whole view.
        for module in [nil, "0", "00", "", "7-all", "a"] as [String?] {
            _ = try await adapter.listExecutionTasksPage(executionId: "12", browseType: "wait", module: module, page: 1, limit: 50,
                                                         sort: .newest, cancel: nil).get()
        }
        XCTAssertEqual(server.paths, Array(repeating: "execution-task-12-wait-0-id_desc-0-50-1.json", count: 7))
        XCTAssertEqual(ZenTaoClient.moduleParam("165"), "165")
        XCTAssertNil(ZenTaoClient.moduleParam("0"))
        XCTAssertNil(ZenTaoClient.moduleParam("1-all"))
    }

    func testAPageInAnotherStatusIsReadAgainAndNeverPassedOffAsTheViews() async throws {
        // Once: something else moved the session between the two requests. The pair runs again and is right.
        let server = ModuleViewServer()
        server.strays = ["closed"]
        let adapter = makeAdapter(server.stub)
        let page = try await adapter.listExecutionTasksPage(executionId: "12", browseType: "done", module: "7", page: 1, limit: 50,
                                                            sort: .newest, cancel: nil).get()
        XCTAssertEqual(page.tickets.map(\.providerStatus), ["done"])
        XCTAssertEqual(server.paths.count, 4, "status, module (wrong), status, module")

        // Twice: an error, so the column says it could not load rather than show another column's tasks.
        let broken = ModuleViewServer()
        broken.strays = ["closed", "wait"]
        let failed = await makeAdapter(broken.stub).listExecutionTasksPage(executionId: "12", browseType: "done", module: "7", page: 1, limit: 50,
                                                                           sort: .newest, cancel: nil)
        XCTAssertNotNil(failed.failure)
    }

    func testViewFitsChecksOnlyViewsOfOneStatus() {
        let done: [JSON] = [["status": "done"], ["status": "changed"], ["id": 3]]
        XCTAssertTrue(ZenTaoClient.viewFits(done, ZenTaoClient.taskViewStatuses["done"]))
        XCTAssertFalse(ZenTaoClient.viewFits(done + [["status": "wait"]], ZenTaoClient.taskViewStatuses["done"]))
        XCTAssertTrue(ZenTaoClient.viewFits(done + [["status": "wait"]], ZenTaoClient.taskViewStatuses["all"]), "a mixed view has nothing to check")
        XCTAssertTrue(ZenTaoClient.viewFits([], ZenTaoClient.bugViewStatuses["toclosed"]))
        XCTAssertFalse(ZenTaoClient.viewFits([["status": "active"]], ZenTaoClient.bugViewStatuses["toclosed"]))
    }

    /// The board opens six columns at once, each a module view of its own status, beside plain views: every page must
    /// still be in its own status although the status lives in one session.
    func testModuleViewsReadTogetherEachGetTheirOwnStatus() async throws {
        let server = ModuleViewServer()
        server.delay = 3
        let adapter = makeAdapter(server.stub)
        let statuses = ["wait", "doing", "pause", "done", "closed", "cancel"]
        let results = await withTaskGroup(of: (String, [String]).self) { group -> [(String, [String])] in
            for round in 0..<4 {
                for status in statuses {
                    group.addTask {
                        let page = await adapter.listExecutionTasksPage(executionId: "12", browseType: status, module: "\(7 + round)", page: 1,
                                                                        limit: 50, sort: .newest, cancel: nil)
                        return (status, page.value?.tickets.map(\.providerStatus) ?? ["failed"])
                    }
                    // Plain views of the whole execution run at the same time.
                    group.addTask {
                        let page = await adapter.listExecutionTasksPage(executionId: "12", browseType: status, page: 1, limit: 50, sort: .newest, cancel: nil)
                        return (status, page.value?.tickets.map(\.providerStatus) ?? ["failed"])
                    }
                }
            }
            var out: [(String, [String])] = []
            for await r in group { out.append(r) }
            return out
        }
        XCTAssertEqual(results.count, 48)
        for (status, got) in results { XCTAssertEqual(got, [status]) }
    }

    func testTheGateLetsPlainViewsRunTogetherAndAModuleViewAlone() async {
        let gate = ZenTaoListGate()
        await gate.enterPlain()
        await gate.enterPlain()
        let entered = Flag()
        let module = Task { () -> String? in
            let left = await gate.enterAlone()
            entered.set()
            return left
        }
        try? await Task.sleep(for: .milliseconds(40))
        XCTAssertFalse(entered.isSet, "two plain views are still being read")
        await gate.leavePlain()
        try? await Task.sleep(for: .milliseconds(40))
        XCTAssertFalse(entered.isSet)
        await gate.leavePlain()
        let left = await module.value
        XCTAssertNil(left, "plain views may have left the session on any status")

        // While it runs alone a plain view waits; afterwards the gate remembers the status it left.
        let plain = Task { await gate.enterPlain(); await gate.leavePlain() }
        try? await Task.sleep(for: .milliseconds(40))
        await gate.leaveAlone(status: "done")
        await plain.value
        let afterPlain = await gate.enterAlone()
        XCTAssertNil(afterPlain, "a plain view ran in between")
        await gate.leaveAlone(status: "done")
        let remembered = await gate.enterAlone()
        XCTAssertEqual(remembered, "done")
        await gate.leaveAlone(status: nil)
    }
}

private final class Flag: @unchecked Sendable {
    private let lock = NSLock()
    private var on = false
    var isSet: Bool { lock.withLock { on } }
    func set() { lock.withLock { on = true } }
}

/// What the boards do with it: which views they read, what they show and what the module tree counts.
@MainActor
final class ZentaoModuleStreamsTests: XCTestCase {
    private func task(_ key: String, module: String, status: String = "wait") -> Ticket {
        var t = boardTask(key, providerStatus: status, status: status == "wait" ? .todo : .inprogress)
        t.providerEntity = .zentaoTask(ZenTaoTaskEntity(execution: "e1", module: module))
        return t
    }
    private func bug(_ key: String, module: String) -> Ticket {
        var t = boardBug(key)
        t.providerEntity = .zentaoBug(ZenTaoBugEntity(product: "p1", module: module))
        return t
    }
    private let paths = [ZentaoModulePath(id: "3", path: "Chat"), ZentaoModulePath(id: "4", path: "Wallet"),
                         ZentaoModulePath(id: "7", path: "Wallet/Share"), ZentaoModulePath(id: "9", path: "Feed")]

    /// An execution whose Not started view is longer than a page: a first page of Chat (3) tasks, then three of
    /// Wallet/Share (7) and two of Feed (9) the first page does not reach.
    private func env(more: [Ticket] = []) async -> (BoardsEnv, firstPage: Int) {
        // The page size is the board's own: one probe view tells it.
        let probe = BoardsEnv(section: ZentaoSection.tasks)
        probe.state.openExecution(probe.execution("e1"))
        await probe.wait { !probe.pages.calls.isEmpty }
        let limit = probe.pages.calls.first?.limit ?? 50

        let chat = (1...limit).map { task("\($0)", module: "3") }
        let share = ["901", "902", "903"].map { task($0, module: "7") }
        let feed = ["951", "952"].map { task($0, module: "9") }
        let env = BoardsEnv(section: ZentaoSection.tasks, tickets: chat + share + feed + more)
        env.pages.script = ["wait": chat + share + feed + more]
        env.state.openExecution(env.execution("e1"))
        env.state.moduleNames["t:zt1:e1"] = .loaded(paths)
        await env.wait { env.state.taskStreams.views[.notStarted]?.started == true && env.state.taskBoard.scoped.count == limit }
        return (env, limit)
    }

    private func shown(_ env: BoardsEnv) -> [String] { env.state.shownTickets(bugs: false).map(\.externalKey).sorted() }
    private func moduleCalls(_ env: BoardsEnv) -> [FakeViewPages.Call] { env.pages.calls.filter { $0.module != nil } }
    private func counts(_ env: BoardsEnv) -> [String: Int] {
        let tree = ZentaoNavLogic.moduleTree(bugs: false, query: env.state.taskBoard.boardQuery, bugTab: env.state.bugTab,
                                             leader: env.state.leader(bugs: false), paths: paths, hideEmpty: false)
        return Dictionary(uniqueKeysWithValues: tree.nodes.map { ($0.id, $0.count) })
    }

    func testPickingAModuleReadsThatModulesViewsAndShowsItsTasksOnly() async {
        let (env, limit) = await env()
        XCTAssertEqual(env.state.taskBoard.scoped.count, limit, "the first page holds Chat tasks only")
        XCTAssertTrue(moduleCalls(env).isEmpty)

        env.state.taskBoard.selectModule("7")
        await env.wait { self.shown(env) == ["901", "902", "903"] }

        XCTAssertEqual(shown(env), ["901", "902", "903"], "tasks the execution's first page never reached")
        XCTAssertEqual(env.state.taskModule, "7")
        // The view with pages left is asked for the module, from its first page. The others were loaded to their end
        // (they hold nothing): what they have of the module is known without asking.
        let asked = moduleCalls(env)
        XCTAssertEqual(asked.map(\.browseType), ["wait"])
        XCTAssertTrue(asked.allSatisfy { $0.module == "7" && $0.page == 1 && $0.scope == "e1" && $0.kind == "tasks" })
        XCTAssertTrue(env.state.taskModuleStreams.views.values.allSatisfy { $0.started && !$0.hasMore }, "every column has its answer")
        // The execution's own views are not paged through to find them.
        XCTAssertFalse(env.pages.calls.contains { $0.module == nil && $0.page > 1 })
    }

    /// A view loaded to its end holds the module's tickets already: picking the module asks ZenTao nothing (it used
    /// to cost two requests a column, each about half a second, one after another on the session).
    func testAViewLoadedToItsEndAnswersTheModuleWithoutAskingZenTao() async {
        let open = [task("1", module: "3"), task("2", module: "7"), task("3", module: "7"), task("4", module: "4")]
        let doing = [task("5", module: "7", status: "doing"), task("6", module: "9", status: "doing")]
        let env = BoardsEnv(section: ZentaoSection.tasks, tickets: open + doing)
        env.pages.script = ["wait": open, "doing": doing]
        env.state.openExecution(env.execution("e1"))
        env.state.moduleNames["t:zt1:e1"] = .loaded(paths)
        await env.wait { env.state.taskStreams.views.values.allSatisfy(\.started) && env.state.taskBoard.scoped.count == 6 }
        let before = env.pages.calls.count

        env.state.taskBoard.selectModule("7")
        await env.wait { env.state.taskModuleStreams.views[.notStarted]?.started == true && self.shown(env) == ["2", "3", "5"] }
        XCTAssertEqual(shown(env), ["2", "3", "5"])
        XCTAssertEqual(env.pages.calls.count, before, "nothing was asked")
        XCTAssertEqual(env.state.taskStream(.notStarted).total, 2, "the column's footer counts the module's own")
        XCTAssertEqual(env.state.taskStream(.inProgress).total, 1)
        XCTAssertFalse(env.state.taskHasMore)

        // A module with modules inside answers theirs too, as ZenTao does.
        env.state.taskBoard.selectModule("4")
        await env.wait { env.state.taskModule == "4" && env.state.taskModuleStreams.views[.notStarted]?.started == true }
        XCTAssertEqual(env.state.taskStream(.notStarted).total, 3, "Wallet's task and Wallet/Share's two")
        XCTAssertEqual(shown(env), ["4"], "the board shows Wallet's own")
        XCTAssertEqual(env.pages.calls.count, before)

        // The board's refresh reads the execution's views again, and the module's from them.
        await env.state.refreshShownBoards()
        XCTAssertTrue(moduleCalls(env).isEmpty)
    }

    func testAViewThatFailedOrNamesTicketsNotReceivedYetIsStillAskedOfZenTao() async {
        let (env, _) = await env()
        XCTAssertNil(env.state.loadedModulePage(bugs: nil, tasks: .notStarted, module: "7"), "pages are left")
        XCTAssertEqual(env.state.loadedModulePage(bugs: nil, tasks: .paused, module: "7")?.total, 0, "an empty view holds nothing of any module")
        XCTAssertNil(env.state.loadedModulePage(bugs: .unresolved, tasks: nil, module: "7"), "no product is open: the bug views never loaded")

        // The view says it loaded two tasks the board's store does not hold yet (a page's tickets arrive a moment later).
        let late = [task("71", module: "7", status: "pause"), task("72", module: "7", status: "pause")]
        let other = BoardsEnv(section: ZentaoSection.tasks, tickets: [late[0]])
        other.pages.script = ["pause": late]
        other.state.openExecution(other.execution("e1"))
        other.state.moduleNames["t:zt1:e1"] = .loaded(paths)
        await other.wait { other.state.taskStreams.views[.paused]?.started == true }
        XCTAssertNil(other.state.loadedModulePage(bugs: nil, tasks: .paused, module: "7"))
        other.state.taskBoard.selectModule("7")
        await other.wait { other.pages.calls.contains { $0.module == "7" && $0.browseType == "pause" } }
        XCTAssertTrue(other.pages.calls.contains { $0.module == "7" && $0.browseType == "pause" })
    }

    /// ZenTao answers a session's requests one at a time: a column the status filter hides is not read at every
    /// refresh, and is read when it is put on screen.
    func testARefreshReadsTheColumnsOnScreenAndAHiddenOneOnceItShows() async {
        let open = [task("1", module: "3")], done = [task("8", module: "3", status: "done")]
        let env = BoardsEnv(section: ZentaoSection.tasks, tickets: open + done + [task("9", module: "7", status: "done")])
        env.pages.script = ["wait": open, "done": done]
        env.state.openExecution(env.execution("e1"))
        await env.wait { env.state.taskStreams.views.count == 6 && env.state.taskStreams.views.values.allSatisfy(\.started) }
        let before = env.pages.calls.count

        await env.state.refreshShownBoards()
        XCTAssertEqual(Set(env.pages.calls.dropFirst(before).map(\.browseType)), ["wait", "doing", "pause"], "the board opens on the open statuses")
        XCTAssertEqual(env.state.taskHeadsSkipped, [.doneVerify, .closed, .canceled])

        // Task 9 was finished elsewhere meanwhile: Done shows it as soon as the column is put on screen.
        env.pages.script["done"] = [task("9", module: "7", status: "done")] + done
        let quiet = env.pages.calls.count
        env.state.taskBoard.toggleZenTaoStatus(ZenTaoTaskColumn.doneVerify.name)
        await env.wait { env.state.taskStreams.views[.doneVerify]?.ids.count == 2 }
        XCTAssertEqual(env.state.taskStreams.views[.doneVerify]?.ids.count, 2)
        XCTAssertEqual(env.pages.calls.dropFirst(quiet).map(\.browseType), ["done"], "the column put on screen, once")
        XCTAssertEqual(env.state.taskHeadsSkipped, [.closed, .canceled])
        // With every column on screen a refresh reads them all, as before.
        env.state.taskBoard.clearFacet(.status)
        await env.wait { env.state.taskHeadsSkipped.isEmpty }
        let all = env.pages.calls.count
        await env.state.refreshShownBoards()
        XCTAssertEqual(Set(env.pages.calls.dropFirst(all).map(\.browseType)), Set(ZenTaoTaskColumn.allCases.map(\.browseType)))
    }

    func testTheColumnPagesThroughTheModuleNotTheExecution() async {
        let (env, _) = await env()
        env.state.taskBoard.selectModule("7")
        await env.wait { env.state.taskModuleStreams.views[.notStarted]?.started == true }

        let column = env.state.taskStream(.notStarted)
        XCTAssertEqual(column.total, 3, "the footer counts the module's tasks")
        XCTAssertFalse(column.hasMore)
        XCTAssertFalse(env.state.taskHasMore)
        XCTAssertTrue(env.state.taskStreams.views[.notStarted]?.hasMore ?? false, "the execution's view still has pages left")
        // The board opens on the open statuses, which is a filter of its own: without it only the module is left.
        XCTAssertTrue(env.state.filterHidesTickets(bugs: false))
        env.state.taskBoard.clearFacet(.status)
        XCTAssertTrue(env.state.taskBoard.filter.narrowsTickets, "the module is still picked")
        XCTAssertFalse(env.state.filterHidesTickets(bugs: false), "ZenTao narrowed the pages: nothing read is hidden")
        XCTAssertFalse(env.state.scansPages(bugs: false))
    }

    func testTheModuleTreeKeepsEveryModulesCount() async {
        let (env, limit) = await env()
        XCTAssertEqual(counts(env)["3"], limit)
        XCTAssertEqual(counts(env)["7"], 0, "not reached yet")

        env.state.taskBoard.selectModule("7")
        await env.wait { self.counts(env)["7"] == 3 }
        XCTAssertEqual(counts(env)["7"], 3)
        XCTAssertEqual(counts(env)["3"], limit, "the other modules keep what was loaded of them")

        env.state.taskBoard.selectModule("9")
        await env.wait { self.counts(env)["9"] == 2 }
        XCTAssertEqual(counts(env), ["3": limit, "4": 0, "7": 3, "9": 2], "the module picked before keeps its count")
        XCTAssertEqual(shown(env), ["951", "952"])
        XCTAssertEqual(Set(moduleCalls(env).compactMap(\.module)), ["7", "9"])
    }

    func testAllModulesGoesBackToTheExecutionsViewsAndKeepsWhatTheModuleLoaded() async {
        let (env, limit) = await env()
        env.state.taskBoard.selectModule("7")
        await env.wait { self.shown(env).count == 3 }
        let before = moduleCalls(env).count

        env.state.taskBoard.selectModule(nil)
        await env.wait { env.state.taskModule == nil }

        XCTAssertNil(env.state.taskModule)
        XCTAssertTrue(env.state.taskStreamsInUse === env.state.taskStreams)
        XCTAssertEqual(env.state.taskBoard.scoped.count, limit + 3)
        XCTAssertEqual(counts(env)["7"], 3)
        XCTAssertEqual(moduleCalls(env).count, before, "nothing more is asked of the module")
        XCTAssertTrue(env.state.taskModuleStreams.views.isEmpty)
    }

    func testAModuleWithModulesInsideShowsItsOwnTasksAndStillScansPages() async {
        let (env, _) = await env(more: [task("801", module: "4")])
        env.pages.moduleChildren = ["4": ["7"]]
        env.state.taskBoard.clearFacet(.status)

        env.state.taskBoard.selectModule("4")
        await env.wait { self.shown(env) == ["801"] }

        XCTAssertEqual(shown(env), ["801"], "ZenTao answers Wallet/Share too; the board shows Wallet's own")
        XCTAssertEqual(env.state.taskStream(.notStarted).total, 4)
        XCTAssertTrue(env.state.filterHidesTickets(bugs: false), "some of what is read is hidden, so a load reads several pages")
        XCTAssertEqual(counts(env)["7"], 3, "and the module inside is counted from the same pages")
    }

    func testAServerThatDoesNotNarrowTheViewsLeavesTheBoardFilteringWhatItReads() async {
        let (env, _) = await env()
        env.pages.narrowsModules = false
        env.state.taskBoard.clearFacet(.status)

        env.state.taskBoard.selectModule("7")
        await env.wait { env.state.unnarrowedModuleViews.contains("tasks") }

        XCTAssertEqual(env.state.unnarrowedModuleViews, ["tasks"], "the page asked for Wallet/Share came with Chat tasks")
        XCTAssertTrue(env.state.filterHidesTickets(bugs: false), "so a load reads several pages again, as before")
        XCTAssertTrue(env.state.scansPages(bugs: false))
        XCTAssertTrue(shown(env).allSatisfy { ["901", "902", "903"].contains($0) }, "and only the module's tasks ever show")
    }

    func testModuleFamilyIsTheModuleAndThoseInsideIt() async {
        let (env, _) = await env()
        XCTAssertEqual(env.state.moduleFamily("4", bugs: false), ["4", "7"])
        XCTAssertEqual(env.state.moduleFamily("7", bugs: false), ["7"])
        XCTAssertEqual(env.state.moduleFamily("404", bugs: false), ["404"])
    }

    func testSeveralModulesOrNoModuleAreFilteredFromWhatIsLoaded() async {
        let (env, _) = await env()
        env.state.taskBoard.toggleModule("3")
        env.state.taskBoard.toggleModule("7")
        await env.wait { false }
        XCTAssertEqual(env.state.taskBoard.filter.modules, ["3", "7"])
        XCTAssertNil(env.state.taskModule)
        env.state.taskBoard.selectModule("0")
        await env.wait { false }
        XCTAssertNil(env.state.taskModule, "ZenTao reads module 0 as every module")
        XCTAssertTrue(moduleCalls(env).isEmpty)
        XCTAssertTrue(env.state.filterHidesTickets(bugs: false))
    }

    func testAnotherExecutionStartsTheModuleViewsOver() async {
        let (env, _) = await env()
        env.state.taskBoard.selectModule("7")
        await env.wait { self.shown(env).count == 3 }

        env.state.openExecution(env.execution("e2", "Sprint 2"))
        await env.wait { env.state.taskModuleKept.isEmpty && env.state.taskModule == env.state.pickedModule(bugs: false) }

        XCTAssertTrue(env.state.taskModuleKept.isEmpty, "what a module loaded belongs to its execution")
        XCTAssertEqual(env.state.taskModule, env.state.pickedModule(bugs: false))
        XCTAssertTrue(moduleCalls(env).filter { $0.scope == "e2" }.allSatisfy { $0.module == env.state.taskModule })
    }

    func testATeamsBoardReadsNoModuleViews() async {
        let (env, _) = await env()
        env.state.openTeam(ZenTaoTeamGroup(accountId: "zt1", name: "Mobile", members: [ZenTaoTeamMember(login: "cat", name: "Cat")]), bugs: false)
        env.state.taskBoard.selectModule("7")
        await env.wait { false }
        XCTAssertNil(env.state.pickedModule(bugs: false))
        XCTAssertNil(env.state.taskModule)
        XCTAssertTrue(moduleCalls(env).isEmpty)
    }

    /// Whether the bug board's opening views have all read their first page.
    private func opened(_ env: BoardsEnv) -> Bool {
        ZentaoUIState.openingBugStreams(related: false).allSatisfy { env.state.bugStreams.views[$0]?.started == true }
    }

    func testPickingAModuleOnTheBugBoardReadsItsBugViews() async {
        let all = [bug("1", module: "3"), bug("2", module: "7"), bug("3", module: "7")]
        let env = BoardsEnv(section: ZentaoSection.bugs, tickets: all)
        env.pages.script = ["unresolved": all]
        env.state.openProduct(env.product())
        env.state.moduleNames["b:zt1:p1"] = .loaded(paths)
        await env.wait { self.opened(env) && env.state.bugBoard.scoped.count == 3 }

        env.state.bugBoard.selectModule("7")
        await env.wait { env.state.bugModuleStreams.views[.unresolved]?.started == true }

        XCTAssertEqual(env.state.bugModule, "7")
        XCTAssertNil(env.state.taskModule, "the Tasks board keeps its own module")
        XCTAssertTrue(env.pages.calls.allSatisfy { $0.module == nil }, "the product's three bugs are all loaded: the module's are among them")
        // Before the module list is in, what is inside a module is not known: ZenTao is asked, as it was.
        let unlisted = BoardsEnv(section: ZentaoSection.bugs, tickets: all)
        unlisted.pages.script = ["unresolved": all]
        unlisted.state.openProduct(unlisted.product())
        await unlisted.wait { self.opened(unlisted) }
        unlisted.state.bugBoard.selectModule("7")
        await unlisted.wait { unlisted.state.bugModuleStreams.views[.unresolved]?.started == true }
        XCTAssertEqual(Set(unlisted.pages.calls.filter { $0.module == "7" }.map(\.browseType)), ["unconfirmed", "unresolved", "toclosed"])
        XCTAssertEqual(env.state.shownTickets(bugs: true).map(\.externalKey).sorted(), ["2", "3"])
        XCTAssertEqual(env.state.bugModuleStreams.views[.unresolved]?.total, 2)
        XCTAssertTrue(env.state.bugStreamsInUse === env.state.bugModuleStreams)
    }

    func testPickingAModuleOnALongBugViewReadsItsBugViews() async {
        let probe = BoardsEnv(section: ZentaoSection.bugs)
        probe.state.openProduct(probe.product())
        await probe.wait { !probe.pages.calls.isEmpty }
        let limit = probe.pages.calls.first?.limit ?? 50
        let all = (1...limit).map { bug("\($0)", module: "3") } + [bug("901", module: "7"), bug("902", module: "7")]
        let env = BoardsEnv(section: ZentaoSection.bugs, tickets: all)
        env.pages.script = ["unresolved": all]
        env.state.openProduct(env.product())
        env.state.moduleNames["b:zt1:p1"] = .loaded(paths)
        await env.wait { self.opened(env) && env.state.bugBoard.scoped.count == limit }

        env.state.bugBoard.selectModule("7")
        await env.wait { env.state.shownTickets(bugs: true).count == 2 }

        let asked = env.pages.calls.filter { $0.module != nil }
        XCTAssertEqual(asked.map(\.browseType), ["unresolved"], "the view with pages left; the empty ones are known")
        XCTAssertTrue(asked.allSatisfy { $0.module == "7" && $0.kind == "bugs" && $0.scope == "p1" })
        XCTAssertEqual(env.state.shownTickets(bugs: true).map(\.externalKey).sorted(), ["901", "902"])
        XCTAssertEqual(env.state.bugModuleStreams.views[.unresolved]?.total, 2)
    }
}

/// The rule that merges a module's loads into the board's.
final class PagedViewLoadsAddingTests: XCTestCase {
    func testWhatAModuleLoadedJoinsAViewThatHasLoaded() {
        let read: Set<String>? = ["a"], unread: Set<String>? = nil
        let loads = PagedViewLoads<String>(["wait": read, "doing": unread], partial: ["wait"])
        let merged = loads.adding(["wait": ["b"], "doing": ["c"], "done": ["d"]])
        let both: Set<String>? = ["a", "b"]
        XCTAssertEqual(merged, PagedViewLoads<String>(["wait": both, "doing": unread], partial: ["wait"]),
                       "a view not read yet stays unread (all its cached tickets show); a view the board lacks is not made up")
        XCTAssertEqual(loads.adding([:]), loads)
    }
}
