/// Not in the Flutter app: the module tree shows ZenTao's own count of each module's tasks, not only what was loaded.
import CoreDomain
import SharedKit
import XCTest
@testable import ToolZenTao

/// A ZenTao that counts as the real one does: the session remembers the status view last opened, `bymodule` answers
/// that status for the module and the modules inside it, and the report counts the list last read - or cannot be used.
private final class CountServer: @unchecked Sendable {
    enum Report { case works, refused, anotherList }
    private let lock = NSLock()
    private var status = "unclosed"
    /// status -> module -> the module's own tasks (`"0"`: no module).
    let own: [String: [String: Int]]
    let inside: [String: [String]] = ["2": ["3", "7", "9"], "5": ["6"]]
    let report: Report
    init(own: [String: [String: Int]], report: Report) { self.own = own; self.report = report }

    private(set) lazy var stub = StubServer { [unowned self] req in .tokenOr(req) { self.answer(req.path) } }
    private var names: [String] { stub.requests.map { String($0.path.split(separator: "/").last ?? "") } }
    var modulesAsked: [String] { names.filter { $0.contains("-bymodule-") }.map { String($0.split(separator: "-")[4]) } }
    var sizes: [String] { names.filter { $0.hasPrefix("execution-task-") }.map { String($0.replacingOccurrences(of: ".json", with: "").split(separator: "-")[7]) } }
    var reportsAsked: Int { names.filter { $0.hasPrefix("task-report-") }.count }

    private func family(_ module: String, _ counts: [String: Int]) -> Int {
        (counts[module] ?? 0) + (inside[module] ?? []).reduce(0) { $0 + family($1, counts) }
    }
    private func answer(_ path: String) -> StubResponse {
        let name = String(path.split(separator: "/").last ?? "")
        let parts = name.replacingOccurrences(of: ".json", with: "").split(separator: "-").map(String.init)
        if name.hasPrefix("task-report-") {
            let counts: [String: Int]
            switch report {
            case .refused: return .json(["load": "/user-deny-task-report.html"])
            case .anotherList: counts = ["3": 4000, "0": 1000]
            case .works: counts = lock.withLock { own[status] ?? [:] }
            }
            return .json(wrapped(["datas": ["tasksPerModule": counts.mapValues { ["name": "/x", "value": $0] as JSON }] as JSON]))
        }
        let view = parts[3], param = parts[4]
        let (shown, total): (String, Int) = lock.withLock {
            if view != "bymodule" { status = view }
            let counts = own[status] ?? [:]
            return (status, view == "bymodule" ? family(param, counts) : counts.values.reduce(0, +))
        }
        let one: JSON = ["id": 1, "name": "t", "status": shown, "module": param]
        return .json(wrapped(["tasks": total > 0 ? [one] : [JSON](), "pager": ["recTotal": total] as JSON]))
    }
}

/// What goes to ZenTao: the status view (one record) and then its "tasks per module" report.
final class ZenTaoModuleCountRequestTests: XCTestCase {
    private func server(total: Int, report: Any?) -> StubServer {
        StubServer { req in
            .tokenOr(req) {
                if req.path.contains("execution-task-") { return .json(wrapped(["tasks": [Any](), "pager": ["recTotal": total] as JSON])) }
                if req.path.contains("task-report-"), let report { return .json(wrapped(report as? JSON ?? [:])) }
                return .json(wrapped(["locate": "/user-deny-task-report.html"]))
            }
        }
    }
    private func rows(_ counts: [String: Int]) -> JSON {
        ["datas": ["tasksPerModule": counts.mapValues { ["name": "/x", "value": $0, "percent": 0.1] as JSON }] as JSON, "title": "Report"]
    }

    func testCountsComeFromTheReportOfTheStatusViewJustOpened() async throws {
        let server = server(total: 7, report: rows(["165": 5, "0": 2]))
        let counts = try await makeAdapter(server).countExecutionTasksByModule(executionId: "12", browseType: "done", modules: [], cancel: nil).get()
        XCTAssertEqual(counts, ["165": 5, "0": 2])
        let sent = server.requests.filter { !$0.path.hasSuffix("/tokens") }
        XCTAssertEqual(sent.map(\.method), ["GET", "POST"])
        XCTAssertTrue(sent[0].path.hasSuffix("/execution-task-12-done-0-id_desc-0-1-1.json"), "one record is enough to set the list the report counts")
        XCTAssertTrue(sent[1].path.hasSuffix("/task-report-12-done-default.json"))
        let body = String(data: sent[1].body ?? Data(), encoding: .utf8)?.removingPercentEncoding ?? ""
        XCTAssertTrue(body.contains("charts[]=tasksPerModule"), body)
    }

    /// A team folder (2) holding Long (3), Thanh (7) and Jun (9), and an empty folder (5) holding one module (6).
    private let tree = [ZenTaoModuleLink(id: "2", parent: nil), ZenTaoModuleLink(id: "3", parent: "2"), ZenTaoModuleLink(id: "7", parent: "2"),
                        ZenTaoModuleLink(id: "9", parent: "2"), ZenTaoModuleLink(id: "5", parent: nil), ZenTaoModuleLink(id: "6", parent: "5")]

    func testAZenTaoWhoseReportCannotBeUsedIsAskedModuleByModule() async throws {
        for report in [CountServer.Report.refused, .anotherList] {
            let server = CountServer(own: ["wait": ["3": 20, "7": 5, "0": 1], "doing": ["9": 4, "2": 1]], report: report)
            let adapter = makeAdapter(server.stub)
            let wait = try await adapter.countExecutionTasksByModule(executionId: "12", browseType: "wait", modules: tree, cancel: nil).get()
            XCTAssertEqual(wait, ["3": 20, "7": 5, "0": 1], "\(report)")
            XCTAssertEqual(server.modulesAsked, ["2", "5", "3", "7"],
                           "nothing is in the empty folder, and Long and Thanh account for the team: Jun (9) and 6 are not asked")
            XCTAssertEqual(server.reportsAsked, 1)
            // The next count does not try the report again, and a folder's own tasks are told from its modules'.
            let doing = try await adapter.countExecutionTasksByModule(executionId: "12", browseType: "doing", modules: tree, cancel: nil).get()
            XCTAssertEqual(doing, ["9": 4, "2": 1])
            XCTAssertEqual(server.reportsAsked, 1)
            XCTAssertTrue(server.sizes.allSatisfy { $0 == "1" }, "one record a request: the total is in the pager")
        }
    }

    func testAStatusWithNoTaskAsksNoModule() async throws {
        let server = CountServer(own: ["wait": ["3": 2]], report: .refused)
        let adapter = makeAdapter(server.stub)
        _ = try await adapter.countExecutionTasksByModule(executionId: "12", browseType: "wait", modules: tree, cancel: nil).get()
        let before = server.modulesAsked.count
        let none = try await adapter.countExecutionTasksByModule(executionId: "12", browseType: "pause", modules: tree, cancel: nil).get()
        XCTAssertEqual(none, [:])
        XCTAssertEqual(server.modulesAsked.count, before)
    }

    func testModulesAreLinkedByTheirPathsAndCountedWithoutTheModulesInside() {
        let links = LinkZenTaoModules()(paths: [(id: "2", path: "Team"), (id: "3", path: "Team / Long"), (id: "8", path: "Team/Long/Sub"),
                                                 (id: "4", path: "Gone/Orphan"), (id: "0", path: "/"), (id: "6", path: "Team/Missing/Deep")])
        XCTAssertEqual(links, [ZenTaoModuleLink(id: "2", parent: nil), ZenTaoModuleLink(id: "3", parent: "2"), ZenTaoModuleLink(id: "8", parent: "3"),
                               ZenTaoModuleLink(id: "4", parent: nil), ZenTaoModuleLink(id: "6", parent: "2")],
                       "a module whose folder is not listed hangs from the nearest one that is")
        let own = OwnZenTaoModuleCounts()(totals: ["2": 30, "3": 22, "8": 2, "4": 5], modules: links, whole: 40)
        XCTAssertEqual(own, ["2": 8, "3": 20, "8": 2, "4": 5, "0": 5])
        XCTAssertEqual(OwnZenTaoModuleCounts()(totals: [:], modules: links, whole: 0), [:])
        XCTAssertEqual(OwnZenTaoModuleCounts()(totals: ["2": 3, "3": 4], modules: links, whole: 3), ["3": 4],
                       "a task moved between two requests never counts below zero")
    }

    func testAViewWithNoTasksCountsNothing() async throws {
        let empty = try await makeAdapter(server(total: 0, report: ["datas": ["tasksPerModule": [Any]()] as JSON]))
            .countExecutionTasksByModule(executionId: "12", browseType: "pause", modules: [], cancel: nil).get()
        XCTAssertEqual(empty, [:])
    }

    func testCountsFitAllowsATaskMadeBetweenTheTwoRequestsButNotAnotherList() {
        XCTAssertTrue(ZenTaoClient.countsFit(["1": 5, "0": 2], total: 7))
        XCTAssertTrue(ZenTaoClient.countsFit(["1": 5, "0": 2], total: 8))
        XCTAssertFalse(ZenTaoClient.countsFit(["1": 5, "0": 2], total: 12))
        XCTAssertTrue(ZenTaoClient.countsFit(["1": 5390], total: 5400), "a big view may move by a few")
        XCTAssertFalse(ZenTaoClient.countsFit(["1": 9000], total: 5400))
        XCTAssertTrue(ZenTaoClient.countsFit([:], total: 0))
        XCTAssertNil(ZenTaoClient.moduleCounts(["title": "x"], chart: "tasksPerModule"))
        XCTAssertNil(ZenTaoClient.moduleCounts(["datas": ["tasksPerModule": ["7": ["name": "/a"] as JSON] as JSON]], chart: "tasksPerModule"),
                     "a row with no number is not a count")
        XCTAssertEqual(ZenTaoClient.moduleCounts(["datas": ["tasksPerModule": ["7": ["value": "3"] as JSON] as JSON]], chart: "tasksPerModule"), ["7": 3])
    }
}

/// What the module tree shows.
@MainActor
final class ZentaoModuleCountsTests: XCTestCase {
    private let paths = [ZentaoModulePath(id: "3", path: "Team/Long"), ZentaoModulePath(id: "7", path: "Team/Thanh"),
                         ZentaoModulePath(id: "9", path: "Team/Jun"), ZentaoModulePath(id: "2", path: "Team")]

    private func task(_ key: String, module: String, status: String = "wait") -> Ticket {
        var t = boardTask(key, providerStatus: status, status: status == "wait" ? .todo : .inprogress)
        t.providerEntity = .zentaoTask(ZenTaoTaskEntity(execution: "e1", module: module))
        return t
    }

    /// An execution with two tasks of Long (3) loaded; ZenTao counts far more, in every module.
    private func env(counts: [String: [String: Int]]) async -> BoardsEnv {
        let loaded = [task("1", module: "3"), task("2", module: "3")]
        let env = BoardsEnv(section: ZentaoSection.tasks, tickets: loaded)
        env.pages.script = ["wait": loaded]
        env.pages.moduleCounts = counts
        env.state.openExecution(env.execution("e1"))
        env.state.moduleNames["t:zt1:e1"] = .loaded(paths)
        // The board opens on Not started, In progress and Paused: those are counted.
        await env.wait { env.pages.countCalls.count == 3 && env.state.taskBoard.scoped.count == 2 }
        await env.wait { env.state.taskModuleCounts.count == ["wait", "doing", "pause"].filter { counts[$0] != nil }.count }
        return env
    }
    private let all: [String: [String: Int]] = [
        "wait": ["3": 20, "7": 5, "0": 1], "doing": ["3": 4, "7": 10], "pause": ["9": 1],
        "done": ["3": 240, "7": 135, "9": 60], "closed": ["3": 900], "cancel": [:],
    ]

    private func tree(_ env: BoardsEnv, hideEmpty: Bool = false) -> ZenTaoModuleTree {
        ZentaoNavLogic.moduleTree(bugs: false, query: env.state.taskBoard.boardQuery, bugTab: env.state.bugTab, leader: env.state.leader(bugs: false),
                                  paths: paths, hideEmpty: hideEmpty, counted: env.state.moduleCountsFromServer(bugs: false))
    }
    private func counts(_ env: BoardsEnv) -> [String: Int] { Dictionary(uniqueKeysWithValues: tree(env).nodes.map { ($0.id, $0.count) }) }

    func testEveryModuleShowsItsCountBeforeAnyOfItIsPicked() async {
        let env = await env(counts: all)
        XCTAssertEqual(env.pages.countCalls, ["e1|wait", "e1|doing", "e1|pause"], "a column that is not on screen is not counted")
        XCTAssertEqual(env.pages.countModules, [ZenTaoModuleLink(id: "3", parent: "2"), ZenTaoModuleLink(id: "7", parent: "2"),
                                                ZenTaoModuleLink(id: "9", parent: "2"), ZenTaoModuleLink(id: "2", parent: nil)])
        XCTAssertEqual(counts(env), ["3": 24, "7": 15, "9": 1, "2": 0], "Thanh and Jun were never picked and none of their tasks is loaded")
        XCTAssertEqual(tree(env).total, 41, "All modules: every open task, the one in no module too")
        XCTAssertTrue(env.pages.calls.allSatisfy { $0.module == nil }, "and no module's tasks were read to count them")
    }

    func testTheCountsFollowTheColumnsOnScreen() async {
        let env = await env(counts: all)
        env.state.taskBoard.toggleZenTaoStatus(ZenTaoTaskColumn.doneVerify.name)
        XCTAssertNil(env.state.moduleCountsFromServer(bugs: false), "Done / Verify is on screen and not counted yet")
        await env.wait { env.state.taskModuleCounts[.doneVerify] != nil }
        XCTAssertEqual(env.pages.countCalls.last, "e1|done", "the column put on screen is counted, the others are not counted again")
        XCTAssertEqual(env.pages.countCalls.count, 4)
        XCTAssertEqual(counts(env), ["3": 264, "7": 150, "9": 61, "2": 0])
        env.state.taskBoard.clearFacet(.status)
        await env.wait { env.state.taskModuleCounts.count == 6 }
        XCTAssertEqual(counts(env)["3"], 1164, "no status filter: every column")
        // The module picked does not change the others' counts.
        env.state.taskBoard.selectModule("7")
        XCTAssertEqual(counts(env)["3"], 1164)
        XCTAssertEqual(counts(env)["7"], 150)
    }

    func testAnotherFilterCountsWhatIsLoadedBecauseZenTaoCountedEveryone() async {
        let env = await env(counts: all)
        env.state.taskBoard.toggleAssignee("cat")
        XCTAssertNil(env.state.moduleCountsFromServer(bugs: false))
        env.state.taskBoard.toggleAssignee("cat")
        XCTAssertNotNil(env.state.moduleCountsFromServer(bugs: false))
        env.state.setLeader(ZenTaoLeaderFilter(quick: [.notThisWeek]), bugs: false)
        XCTAssertNil(env.state.moduleCountsFromServer(bugs: false), "a quick chip narrows what the board shows")
        XCTAssertEqual(counts(env)["3"], 0, "the loaded tasks have no date: none is from before this week")
        env.state.setLeader(ZenTaoLeaderFilter(), bugs: false)
        XCTAssertNil(env.state.moduleCountsFromServer(bugs: true), "the bug board counts as before")
    }

    func testAColumnOnScreenThatCouldNotBeCountedFallsBackToWhatIsLoaded() async {
        var some = all
        some["doing"] = nil
        let env = await env(counts: some)
        XCTAssertNil(env.state.moduleCountsFromServer(bugs: false), "In progress is on screen and has no count: a sum without it would be wrong")
        XCTAssertEqual(counts(env), ["3": 2, "7": 0, "9": 0, "2": 0], "as before: the two loaded tasks")
        // Counted again and still failing: what was counted before stays. It is not asked over and over meanwhile.
        let asked = env.pages.countCalls.count
        env.state.taskBoard.toggleModule("3")
        env.state.taskBoard.toggleModule("3")
        await env.wait { false }
        XCTAssertEqual(env.pages.countCalls.count, asked)
    }

    func testHidingEmptyModulesKeepsTheOnesZenTaoCounted() async {
        let env = await env(counts: all)
        XCTAssertEqual(tree(env, hideEmpty: true).nodes.map(\.id), ["3", "7", "9", "2"], "Team stays as the folder of the three")
        env.state.taskBoard.toggleZenTaoStatus(ZenTaoTaskColumn.paused.name)
        XCTAssertEqual(tree(env, hideEmpty: true).nodes.map(\.id), ["3", "7", "2"], "Jun has only a paused task")
    }

    func testAnotherExecutionDropsTheCountsAndARefreshIsNotCountedEveryTime() async {
        let env = await env(counts: all)
        let first = env.pages.countCalls.count
        // The board's periodic refresh: counted not long ago, so not again.
        env.state.reloadTaskModuleCounts(.refresh)
        await env.wait { false }
        XCTAssertEqual(env.pages.countCalls.count, first)
        // Asked for: counted again, and what is on screen stays meanwhile.
        env.pages.moduleCounts["wait"] = ["3": 21]
        env.state.reloadTaskModuleCounts(.now)
        XCTAssertEqual(counts(env)["3"], 24)
        await env.wait { env.state.taskModuleCounts[.notStarted] == ["3": 21] }
        XCTAssertEqual(counts(env)["3"], 25)

        env.state.openExecution(env.execution("e2", "Sprint 2"))
        env.state.moduleNames["t:zt1:e2"] = .loaded(paths)
        XCTAssertTrue(env.state.taskModuleCounts.isEmpty, "the other execution's counts are not shown for this one")
        await env.wait { env.pages.countCalls.filter { $0.hasPrefix("e2|") }.count == 3 }
        XCTAssertEqual(env.pages.countCalls.filter { $0.hasPrefix("e2|") }.count, 3)
        env.state.clearExecution()
        XCTAssertTrue(env.state.taskModuleCounts.isEmpty)
        // An execution whose module list cannot be read is not counted: there is no tree to count for.
        env.state.openExecution(env.execution("e3", "Sprint 3"))
        await env.wait { false }
        XCTAssertFalse(env.pages.countCalls.contains { $0.hasPrefix("e3|") })
    }

    func testBuildTreeCountsWithOrWithoutServerCounts() {
        let build = BuildZenTaoModuleTree()
        let list = paths.map { (id: $0.id, path: $0.path) }
        let loaded = [task("1", module: "3")]
        XCTAssertEqual(build(paths: list, tickets: loaded).nodes.map(\.count), [1, 0, 0, 0])
        XCTAssertEqual(build(paths: list, tickets: loaded).total, 1)
        let counted = build(paths: list, tickets: loaded, counted: ["7": 9, "0": 4, "404": 2])
        XCTAssertEqual(counted.nodes.map(\.count), [0, 9, 0, 0], "the server's counts replace the loaded ones")
        XCTAssertEqual(counted.total, 15, "tasks in no module, and in a module the list does not have yet, are still tasks")
        XCTAssertEqual(build(paths: list, tickets: [], hideEmpty: true, selected: "9", counted: ["7": 9]).nodes.map(\.id), ["7", "9", "2"],
                       "the picked module shows even when empty")
    }
}
