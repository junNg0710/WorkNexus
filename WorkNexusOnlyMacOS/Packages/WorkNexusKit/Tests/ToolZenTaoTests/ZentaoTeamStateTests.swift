import CoreDomain
import XCTest
@testable import ToolZenTao

/// A team group as the scope of the Tasks board.
@MainActor
final class ZentaoTeamStateTests: XCTestCase {
    private final class MemoryGroups: ZenTaoTeamGroupRepository, @unchecked Sendable {
        private let lock = NSLock()
        private var groups: [ZenTaoTeamGroup] = []
        private var continuation: AsyncStream<[ZenTaoTeamGroup]>.Continuation?
        func watchGroups(accountId: String) -> AsyncStream<[ZenTaoTeamGroup]> {
            AsyncStream { c in lock.withLock { continuation = c; c.yield(groups) } }
        }
        func save(_ group: ZenTaoTeamGroup) async -> Outcome<Void> {
            lock.withLock {
                if let i = groups.firstIndex(where: { $0.id == group.id }) { groups[i] = group } else { groups.append(group) }
                continuation?.yield(groups)
            }
            return .success(())
        }
        func delete(id: String) async -> Outcome<Void> {
            lock.withLock { groups.removeAll { $0.id == id }; continuation?.yield(groups) }
            return .success(())
        }
    }

    private func id(_ key: String) -> String { zenTaoTicketId(accountId: "zt1", type: "task", id: key) }
    private let an = ZenTaoTeamMember(login: "an", name: "An Nguyen"), binh = ZenTaoTeamMember(login: "binh", name: "Binh Tran")

    private func env(groups: ZenTaoTeamGroupRepository = NoTeamGroups(), extra: [Ticket] = []) async -> BoardsEnv {
        let tickets = extra + [boardTask("1", execution: "e1", providerStatus: "doing", status: .inprogress, assignee: "an"),
                       boardTask("2", execution: "e2", assignee: "binh"), boardTask("3", execution: "e2", assignee: "carol"),
                       boardTask("4", execution: "e1", assignee: "an"), boardBug("9", assignee: "an")]
        let env = BoardsEnv(section: ZentaoSection.tasks, tickets: tickets, teamGroups: groups)
        env.pages.personWork = ["an": ZenTaoPersonWork(ids: [id("1"), id("4"), "zt1:bug:9"], total: 3, truncated: false),
                                "binh": ZenTaoPersonWork(ids: [id("2")], total: 1, truncated: false)]
        await env.wait { env.state.taskBoard.tickets.count == 5 + extra.count }
        return env
    }

    private func group(_ members: [ZenTaoTeamMember]) -> ZenTaoTeamGroup {
        ZenTaoTeamGroup(id: "g1", accountId: "zt1", name: "Mobile", members: members)
    }

    func testATeamShowsEachPersonsTasksFromEveryExecution() async {
        let env = await env()
        env.state.openTeam(group([an, binh]), bugs: false)
        await env.wait { env.state.taskTeam?.isLoading == false }
        // The tasks of two executions, and not the bug or the task nobody on the team holds.
        XCTAssertEqual(Set(env.state.taskBoard.scoped.map(\.externalKey)), ["1", "2", "4"])
        XCTAssertEqual(env.state.boardMembers(bugs: false).map(\.displayName), ["An Nguyen", "Binh Tran"])
        XCTAssertEqual(env.state.taskTeam?.loads["an"], .loaded(count: 3, total: 3, truncated: false))
        XCTAssertEqual(env.pages.personCalls.sorted(), ["an|false", "binh|false"])
        // The leader bar counts the people of the team, the idle ones too.
        XCTAssertEqual(env.state.workload(bugs: false).map(\.login), ["an", "binh"])
    }

    func testAPersonThatCannotBeReadIsReportedAndRetriedAlone() async {
        let env = await env()
        env.pages.personFailures["binh"] = .network("no right to see this")
        env.state.openTeam(group([an, binh]), bugs: false)
        await env.wait { env.state.taskTeam?.isLoading == false }
        XCTAssertEqual(env.state.taskTeam?.failed, ["binh"])
        XCTAssertFalse(env.state.taskTeam?.allFailed ?? true)
        XCTAssertEqual(Set(env.state.taskBoard.scoped.map(\.externalKey)), ["1", "4"])

        env.pages.personFailures["binh"] = nil
        env.state.loadTeam(bugs: false, only: ["binh"])
        await env.wait { env.state.taskTeam?.failed.isEmpty == true && env.state.taskTeam?.isLoading == false }
        XCTAssertEqual(Set(env.state.taskBoard.scoped.map(\.externalKey)), ["1", "2", "4"])
        XCTAssertEqual(env.pages.personCalls.filter { $0 == "an|false" }.count, 1)   // an was not read again
    }

    func testEveryoneRefusedIsAFailureOfTheWholeTeam() async {
        let env = await env()
        env.pages.personFailures = ["an": .network("x"), "binh": .network("x")]
        env.state.openTeam(group([an, binh]), bugs: false)
        await env.wait { env.state.taskTeam?.isLoading == false }
        XCTAssertTrue(env.state.taskTeam?.allFailed ?? false)
        XCTAssertTrue(env.state.taskBoard.scoped.isEmpty)
    }

    /// The Bugs board, mounted behind Tasks, reads its product's people: they must not show on the team Tasks has open.
    func testTheOtherBoardsPeopleStayOffATeamsStrip() async {
        let tickets = [boardTask("1", execution: "e1", assignee: "an")]
        let product = [ProviderUser(account: "andy-hk", displayName: "Andy-HK-Flutter"), ProviderUser(account: "an", displayName: "An Nguyen")]
        let env = BoardsEnv(section: ZentaoSection.tasks, tickets: tickets, members: product)
        env.pages.personWork = ["an": ZenTaoPersonWork(ids: [id("1")], total: 1, truncated: false)]
        await env.wait { env.state.taskBoard.tickets.count == 1 }
        env.state.openTeam(group([an]), bugs: false)
        env.state.openProduct(env.product())
        env.state.loadBoardMembers(bugs: true)
        await env.wait { env.state.boardMembers(bugs: true).count == 2 }
        await env.wait { env.state.taskTeam?.isLoading == false }
        XCTAssertEqual(env.state.boardMembers(bugs: false).map(\.account), ["an"])
        XCTAssertEqual(env.state.workload(bugs: false).map(\.login), ["an"])
        // Opening a team on Bugs does not drop the reads of the team Tasks shows.
        env.state.openTeam(group([binh]), bugs: true)
        XCTAssertEqual(env.state.taskTeam?.loads["an"], .loaded(count: 1, total: 1, truncated: false))
    }

    func testPickingAnExecutionLeavesTheTeam() async {
        let env = await env()
        env.state.openTeam(group([an]), bugs: false)
        await env.wait { env.state.taskTeam?.isLoading == false }
        XCTAssertNotNil(env.state.taskTeam)
        env.state.openExecution(env.execution("e1", "Sprint 1"))
        XCTAssertNil(env.state.taskTeam)
        XCTAssertTrue(env.state.boardMembers(bugs: false).isEmpty || env.state.taskMembersFor != "team:g1")
    }

    /// The store's stream is what feeds the board; a ticket reassigned since it was read must not stay in the team's view.
    func testAReassignedTicketLeavesTheTeamsView() {
        var scope = ZentaoTeamScope(group: group([an]))
        scope.take([id("1"), id("4")], of: "an", whole: true)
        let held = boardTask("1", assignee: "an"), moved = boardTask("1", assignee: "carol"), other = boardTask("4", assignee: "an")
        XCTAssertEqual(scope.tickets(in: [held, other], bugs: false).map(\.externalKey), ["1", "4"])
        XCTAssertEqual(scope.tickets(in: [moved, other], bugs: false).map(\.externalKey), ["4"])
        // Bugs and tasks are kept apart.
        XCTAssertTrue(scope.tickets(in: [held], bugs: true).isEmpty)
    }

    /// A person's work read whole replaces what they had; a read cut short only adds; a ticket two people hold stays.
    func testAPersonsWorkReadAgainReplacesWhatTheyHad() {
        var scope = ZentaoTeamScope(group: group([an, binh]))
        scope.take([id("1"), id("4")], of: "an", whole: true)
        scope.take([id("2"), id("4")], of: "binh", whole: true)
        scope.take([id("1")], of: "an", whole: true)
        XCTAssertEqual(scope.ids, [id("1"), id("2"), id("4")], "binh still holds 4")
        scope.take([id("2")], of: "binh", whole: true)
        XCTAssertEqual(scope.ids, [id("1"), id("2")])
        scope.take([id("5")], of: "binh", whole: false)
        XCTAssertEqual(scope.ids, [id("1"), id("2"), id("5")])
        // Under ZenTao's own spelling of the login the work is the same person's.
        scope.rename("binh", to: "Binh")
        scope.take([id("5")], of: "Binh", whole: true)
        XCTAssertEqual(scope.ids, [id("1"), id("5")])
    }

    /// The board on a team is read again like any other: what came to its people shows, what left them goes, and the
    /// board never says it is loading.
    func testATeamOnScreenIsReadAgainQuietly() async {
        let env = await env(extra: [boardTask("5", execution: "e2", assignee: "binh")])
        env.state.openTeam(group([an, binh]), bugs: false)
        await env.wait { env.state.taskTeam?.isLoading == false }
        XCTAssertEqual(Set(env.state.taskBoard.scoped.map(\.externalKey)), ["1", "2", "4"])
        // Task 5 was handed to binh; task 4 was closed elsewhere and the store was never told.
        env.pages.personWork["binh"] = ZenTaoPersonWork(ids: [id("2"), id("5")], total: 2, truncated: false)
        env.pages.personWork["an"] = ZenTaoPersonWork(ids: [id("1")], total: 1, truncated: false)
        await env.state.refreshShownBoards()
        XCTAssertEqual(Set(env.state.taskBoard.scoped.map(\.externalKey)), ["1", "2", "5"])
        XCTAssertEqual(env.state.taskTeam?.loads["binh"], .loaded(count: 2, total: 2, truncated: false))
        XCTAssertEqual(env.pages.personCalls.sorted(), ["an|false", "an|false", "binh|false", "binh|false"])

        // A person who cannot be read keeps what was shown, with no error on the board.
        env.pages.personFailures["binh"] = .network("timed out")
        await env.state.refreshShownBoards()
        XCTAssertEqual(env.state.taskTeam?.failed, [])
        XCTAssertEqual(Set(env.state.taskBoard.scoped.map(\.externalKey)), ["1", "2", "5"])

        // A board that is not on screen is not read.
        env.state.taskBoard.isActive = false
        let calls = env.pages.personCalls.count
        await env.state.refreshShownBoards()
        XCTAssertEqual(env.pages.personCalls.count, calls)
    }

    func testSavingAGroupUpdatesTheTeamShownAndReadsOnlyTheNewPerson() async {
        let groups = MemoryGroups()
        let env = await env(groups: groups)
        env.state.loadTeamGroups("zt1")
        let mobile = group([an])
        _ = await groups.save(mobile)
        await env.wait { env.state.teamGroups["zt1"]?.count == 1 }
        env.state.openTeam(mobile, bugs: false)
        await env.wait { env.state.taskTeam?.isLoading == false }

        _ = await groups.save(group([an, binh]))
        await env.wait { env.state.taskTeam?.group.members.count == 2 && env.state.taskTeam?.isLoading == false }
        XCTAssertEqual(Set(env.state.taskBoard.scoped.map(\.externalKey)), ["1", "2", "4"])
        XCTAssertEqual(env.pages.personCalls.filter { $0 == "an|false" }.count, 1)
        XCTAssertEqual(env.state.boardMembers(bugs: false).count, 2)

        _ = await groups.delete(id: "g1")
        await env.wait { env.state.taskTeam == nil }
        XCTAssertNil(env.state.taskTeam)
    }

    // MARK: Derived values are worked out once per change

    func testTheBoardIsBuiltOnceHoweverManyViewsAskAndAgainWhenAnInputChanges() async {
        let env = await env()
        env.state.openExecution(env.execution("e1", "Sprint 1"))
        env.pages.script = ["wait": [boardTask("4", execution: "e1", assignee: "an")], "doing": [boardTask("1", execution: "e1", providerStatus: "doing", status: .inprogress, assignee: "an")]]
        env.state.reopenTaskStreams()
        await env.wait { env.state.taskBoard.scoped.count == 2 }
        let cache = env.state.taskCache
        let before = cache.builds
        // The columns, the header's count, the bulk bar, the people strip and the chips all ask on one redraw.
        for _ in 0..<20 {
            _ = ZentaoBoards.taskBoard(env.state); _ = env.state.shownTickets(bugs: false)
            _ = env.state.workload(bugs: false); _ = env.state.quickCounts(bugs: false); _ = env.state.leaderPool(bugs: false)
        }
        XCTAssertEqual(cache.builds - before, 4, "board, pool, workload and counts: once each")
        // A chip is an input: everything is worked out again, once.
        env.state.updateLeader(bugs: false) { $0.quick = [.unassigned] }
        let afterChip = cache.builds
        for _ in 0..<5 { _ = ZentaoBoards.taskBoard(env.state); _ = env.state.quickCounts(bugs: false) }
        XCTAssertEqual(cache.builds - afterChip, 3, "board, counts and the pool they narrow")
        XCTAssertEqual(ZentaoBoards.taskBoard(env.state).total, 0)
        // And so is the order of the cards.
        env.state.updateLeader(bugs: false) { $0.quick = [] }
        env.state.deps.nav.sortBoardCards(by: .deadline)
        let afterSort = cache.builds
        _ = ZentaoBoards.taskBoard(env.state); _ = ZentaoBoards.taskBoard(env.state)
        XCTAssertEqual(cache.builds - afterSort, 1)
        XCTAssertEqual(ZentaoBoards.taskBoard(env.state).total, 2)
    }

    /// 5 000 tickets through every chip count and the workload: one pass each, well inside a frame or two.
    func testCountingManyTicketsIsQuick() {
        let today = AppDateFormatBridge.iso(Date())
        let many = (0..<5_000).map { i in
            boardTask("\(i)", providerStatus: i % 3 == 0 ? "doing" : "wait", status: i % 3 == 0 ? .inprogress : .todo, deadline: i % 4 == 0 ? today : nil,
                      assignee: ["an", "binh", "chi", nil][i % 4])
        }
        let started = Date()
        let counts = CountQuickFilters()(many)
        let load = SummarizeWorkload()(many)
        let took = Date().timeIntervalSince(started)
        XCTAssertEqual(counts[.unassigned], 1_250)
        XCTAssertEqual(load.reduce(0) { $0 + $1.open }, 5_000)
        XCTAssertLessThan(took, 0.5, "took \(took)s")
    }
}
