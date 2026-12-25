import CoreDomain
import CoreTools
import XCTest
@testable import ToolZenTao

/// The Tasks board finds its execution from the lists kept on disk and asks ZenTao only for the projects that name
/// it: an account of 27 projects used to cost 27 requests at every launch, before the board's own.
@MainActor
final class ZentaoExecutionListsTests: XCTestCase {
    /// An account of `count` projects `pj1`… each holding one execution `e1`…
    private func makeEnv(projects count: Int, stored: Bool = false, pinned: [String] = []) async -> BoardsEnv {
        let env = BoardsEnv(section: ZentaoSection.tasks)
        env.pages.projects = (1...count).map { ProviderProject(id: "pj\($0)", name: "Project \($0)", accountId: "zt1") }
        for n in 1...count { env.pages.executions["pj\(n)"] = [env.execution("e\(n)", "Sprint \(n)", project: "pj\(n)")] }
        if stored { env.pages.storedExecutions = env.pages.executions }
        if !pinned.isEmpty {
            env.store.settings.pinnedExecutions = pinned.map { "zt1:\($0)" }
            env.state.taskBoard.start()
            await env.wait { env.state.taskBoard.settings.pinnedExecutions.count == pinned.count }
        }
        return env
    }

    /// Calls `keepTaskBoardScope` as the section's task does, again and again while what it waits on arrives.
    private func keepScope(_ env: BoardsEnv, rounds: Int = 80, until done: @MainActor () -> Bool) async {
        let account = env.store.accounts["zt1"]!
        for _ in 0..<rounds where !done() {
            env.state.keepTaskBoardScope(account: account, location: env.nav.location(for: "zt1"))
            try? await Task.sleep(for: .milliseconds(10))
        }
    }

    func testWithoutPinsOnlyTheFirstProjectIsAskedForItsExecutions() async {
        let env = await makeEnv(projects: 6)
        await keepScope(env) { env.state.execution != nil }
        XCTAssertEqual(env.state.execution?.executionId, "e1")
        await keepScope(env, rounds: 5) { false }
        XCTAssertEqual(env.pages.executionCalls, ["pj1"], "the other projects are read when the picker opens them")
    }

    func testAPinnedExecutionOpensFromTheListsOnDiskAndOnlyItsProjectIsRead() async {
        let env = await makeEnv(projects: 6, stored: true, pinned: ["e4"])
        env.pages.storedExecutions["pj4"] = [env.execution("e4", "Its old name", project: "pj4")]
        env.pages.executionDelays = ["": 80]
        await keepScope(env) { env.state.execution != nil }
        XCTAssertEqual(env.state.execution?.executionName, "Its old name", "named before ZenTao answered")
        XCTAssertEqual(env.nav.location(for: "zt1").scopeId, "e4")
        await env.wait { env.state.executionReads["zt1:pj4"] == .read }
        await keepScope(env, rounds: 5) { false }
        XCTAssertEqual(env.pages.executionCalls, ["pj4"])
        XCTAssertEqual(env.state.execution?.executionId, "e4")
        XCTAssertEqual(env.state.execution?.executionName, "Sprint 4", "and by the name ZenTao gives it now")
        XCTAssertTrue(env.state.executionListsSettled(accountId: "zt1"))
    }

    func testAPinOfALaterProjectIsNotPassedOverWhenTheFirstProjectAnswers() async {
        let env = await makeEnv(projects: 3, pinned: ["e3"])
        env.pages.executionDelays = ["pj3": 120]
        await keepScope(env) { env.state.execution != nil }
        XCTAssertEqual(env.state.execution?.executionId, "e3")
        XCTAssertEqual(env.pages.executionCalls.sorted(), ["pj1", "pj2", "pj3"], "nothing on disk yet: every project once")
    }

    func testAPinNoListNamesGivesWayOnlyOnceEveryProjectAnswered() async {
        let env = await makeEnv(projects: 3, pinned: ["gone"])
        env.pages.executionDelays = ["pj2": 120]
        await keepScope(env) { env.state.executionReads["zt1:pj1"] == .read }
        XCTAssertNil(env.state.execution, "pj2 is still being read: the pin may be in it")
        XCTAssertFalse(env.state.executionListsSettled(accountId: "zt1"))
        await keepScope(env) { env.state.execution != nil }
        XCTAssertEqual(env.state.execution?.executionId, "e1")
        XCTAssertEqual(env.pages.executionCalls.sorted(), ["pj1", "pj2", "pj3"])
        XCTAssertTrue(env.state.executionListsSettled(accountId: "zt1"), "the pane now lists the pin as gone")
    }

    func testAPinInNoListOnDiskAsksNothingMore() async {
        let env = await makeEnv(projects: 4, stored: true, pinned: ["gone"])
        await keepScope(env) { env.state.execution != nil }
        XCTAssertEqual(env.state.execution?.executionId, "e1")
        await keepScope(env, rounds: 5) { false }
        XCTAssertEqual(env.pages.executionCalls, ["pj1"], "only the project of the execution it opened on")
    }

    func testABoardOpenedOnAnExecutionZenTaoNoLongerListsPicksAgain() async {
        let env = await makeEnv(projects: 2, stored: true, pinned: ["e9"])
        env.pages.storedExecutions["pj2"] = [env.execution("e9", "Closed since", project: "pj2"), env.execution("e2", project: "pj2")]
        env.pages.executionDelays = ["": 60]
        await keepScope(env) { env.state.execution != nil }
        XCTAssertEqual(env.state.execution?.executionId, "e9", "from the list on disk")
        await keepScope(env) { env.state.execution != nil && env.state.execution?.executionId != "e9" }
        XCTAssertEqual(env.state.execution?.executionId, "e1")
        XCTAssertEqual(env.state.executionsOf(accountId: "zt1", projectId: "pj2")?.value?.map(\.id), ["e2"])
    }

    func testAnExecutionTheUserOpenedStaysWhenItsListNoLongerNamesIt() async {
        let env = await makeEnv(projects: 2, stored: true, pinned: ["e9"])
        let closed = env.execution("e9", "Closed since", project: "pj2")
        env.pages.storedExecutions["pj2"] = [closed]
        env.pages.executionDelays = ["": 60]
        await keepScope(env) { env.state.execution != nil }
        env.state.openExecution(closed)
        await env.wait { env.state.executionReads["zt1:pj2"] == .read }
        XCTAssertEqual(env.state.execution?.executionId, "e9")
    }

    func testAReadThatFailedIsNotAskedAgainByTheBoardButIsByThePicker() async {
        let env = await makeEnv(projects: 2)
        env.pages.failingExecutions = ["pj1"]
        await keepScope(env, rounds: 15) { false }
        XCTAssertNil(env.state.execution)
        XCTAssertEqual(env.pages.executionCalls, ["pj1"], "asking again each time a read ends would never stop")
        XCTAssertNotNil(env.state.executionsOf(accountId: "zt1", projectId: "pj1")?.failure)

        env.pages.failingExecutions = []
        env.state.loadExecutions(accountId: "zt1", projectId: "pj1")
        await keepScope(env) { env.state.execution != nil }
        XCTAssertEqual(env.state.execution?.executionId, "e1")
        XCTAssertEqual(env.pages.executionCalls, ["pj1", "pj1"])
    }

    func testAListOnDiskStaysOnScreenWhenItsReadFails() async {
        let env = await makeEnv(projects: 2, stored: true)
        env.pages.failingExecutions = ["pj1"]
        await keepScope(env) { env.state.executionReads["zt1:pj1"] == .failed }
        XCTAssertEqual(env.state.execution?.executionId, "e1", "the board works from what was kept")
        XCTAssertEqual(env.state.executionsOf(accountId: "zt1", projectId: "pj1")?.value?.map(\.id), ["e1"])
    }

    func testThePickersProjectIsReadOnceASession() async {
        let env = await makeEnv(projects: 3, stored: true)
        env.state.loadStoredExecutions("zt1")
        await env.wait { env.state.storedExecutionsShown("zt1") }
        XCTAssertEqual(env.state.executionsOf(accountId: "zt1", projectId: "pj3")?.value?.map(\.id), ["e3"], "shown from disk at once")
        env.pages.executions["pj3"] = [env.execution("e3", project: "pj3"), env.execution("e30", "New", project: "pj3")]
        env.state.loadExecutions(accountId: "zt1", projectId: "pj3")
        env.state.loadExecutions(accountId: "zt1", projectId: "pj3")
        await env.wait { env.state.executionReads["zt1:pj3"] == .read }
        env.state.loadExecutions(accountId: "zt1", projectId: "pj3")
        XCTAssertEqual(env.pages.executionCalls, ["pj3"])
        XCTAssertEqual(env.state.executionsOf(accountId: "zt1", projectId: "pj3")?.value?.map(\.id), ["e3", "e30"])
    }
}
