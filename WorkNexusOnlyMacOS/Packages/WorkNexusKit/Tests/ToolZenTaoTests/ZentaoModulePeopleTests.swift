/// Not in the Flutter app: with a module picked in the tree, the people strip is about that module.
import CoreDomain
import SharedKit
import XCTest
@testable import ToolZenTao

@MainActor
final class ZentaoModulePeopleTests: XCTestCase {
    private func task(_ key: String, module: String, who: String?, status: String = "wait") -> Ticket {
        var t = boardTask(key, providerStatus: status, status: status == "done" ? .done : .todo, assignee: who)
        t.providerEntity = .zentaoTask(ZenTaoTaskEntity(execution: "e1", module: module))
        return t
    }

    /// Long's module (3) holds Long's finished work and a task nobody holds; Thanh's (7) holds Thanh's. Five people are
    /// on the execution.
    private func env() async -> BoardsEnv {
        let people = ["long", "thanh", "jun", "cat", "nam"].map { ProviderUser(account: $0, displayName: $0.capitalized) }
        let all = [task("1", module: "3", who: "long", status: "done"), task("2", module: "3", who: nil),
                   task("3", module: "7", who: "thanh"), task("4", module: "7", who: "thanh")]
        let env = BoardsEnv(section: ZentaoSection.tasks, tickets: all, members: people)
        env.pages.script = ["wait": all.filter { $0.providerStatus == "wait" }, "done": all.filter { $0.providerStatus == "done" }]
        env.state.openExecution(env.execution("e1"))
        env.state.taskBoard.clearFacet(.status)
        await env.wait { env.state.taskBoard.scoped.count == all.count }
        env.state.loadBoardMembers(bugs: false)
        await env.wait { env.state.boardMembers(bugs: false).count == 5 }
        return env
    }

    private func listed(_ env: BoardsEnv) -> [String] {
        let leader = env.state.leader(bugs: false)
        return ZentaoPeopleStrip.listed(env.state.workload(bugs: false), picked: leader.people, narrowing: false,
                                        holders: env.state.moduleHolders(bugs: false)).map(\.login).sorted()
    }

    func testWithNoModulePickedEveryoneOnTheBoardIsListed() async {
        let env = await env()
        XCTAssertNil(env.state.moduleHolders(bugs: false))
        XCTAssertEqual(listed(env), ["", "cat", "jun", "long", "nam", "thanh"])
    }

    func testAPickedModuleListsOnlyThePeopleWhoHoldItsTickets() async {
        let env = await env()
        env.state.pickModule("3", bugs: false)
        await env.wait { env.state.taskBoard.scoped.count == 2 }
        XCTAssertEqual(env.state.moduleHolders(bugs: false), ["long"])
        XCTAssertEqual(listed(env), ["", "long"], "Long is listed though all he holds there is finished; the others hold nothing in the module")
        env.state.pickModule("7", bugs: false)
        await env.wait { env.state.moduleHolders(bugs: false) == ["thanh"] }
        XCTAssertEqual(listed(env), ["thanh"])
        env.state.pickModule(nil, bugs: false)
        XCTAssertEqual(listed(env).count, 6)
    }

    func testPickingAModuleDropsThePeoplePickedAmongEveryone() async {
        let env = await env()
        env.state.updateLeader(bugs: false) { $0.people = ["thanh"] }
        env.state.pickModule("3", bugs: false)
        XCTAssertTrue(env.state.leader(bugs: false).people.isEmpty, "kept, Thanh would hide every task of Long's module")
        await env.wait { env.state.taskBoard.scoped.count == 2 }
        // Picked inside the module, a person narrows it; the same module clicked again changes nothing.
        env.state.updateLeader(bugs: false) { $0.people = ["long"] }
        env.state.pickModule("3", bugs: false)
        XCTAssertEqual(env.state.leader(bugs: false).people, ["long"])
        // Back to all modules: the pick stays, it is a person of the board.
        env.state.pickModule(nil, bugs: false)
        XCTAssertEqual(env.state.leader(bugs: false).people, ["long"])
        XCTAssertTrue(env.state.taskBoard.filter.modules.isEmpty)
    }

    func testThePickedPersonAndTheUnassignedWorkStayListed() {
        let rows = ["long", "thanh", "jun", ""].map { login -> ZenTaoWorkload in
            var row = ZenTaoWorkload(login: login); row.open = login == "jun" ? 0 : 2; return row
        }
        XCTAssertEqual(ZentaoPeopleStrip.listed(rows, picked: [], narrowing: false, holders: ["long"]).map(\.login), ["long", ""])
        XCTAssertEqual(ZentaoPeopleStrip.listed(rows, picked: ["thanh"], narrowing: false, holders: ["long"]).map(\.login), ["long", "thanh", ""])
        XCTAssertEqual(ZentaoPeopleStrip.listed(rows, picked: [], narrowing: true, holders: nil).map(\.login), ["long", "thanh", ""],
                       "as before: under a chip or keyword, people with nothing left are not listed")
        XCTAssertEqual(ZentaoPeopleStrip.listed(rows, picked: [], narrowing: false, holders: nil).count, 4)
    }
}
