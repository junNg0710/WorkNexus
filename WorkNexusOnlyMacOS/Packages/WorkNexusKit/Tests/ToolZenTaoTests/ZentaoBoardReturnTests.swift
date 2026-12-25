import AppKit
import CoreDomain
import CoreUI
import SharedKit
import SwiftUI
import XCTest
@testable import ToolZenTao

/// Not in the Flutter app. A board left for another place stays in memory as it was. Coming back to it - or clicking
/// its rail button again - reads it at once: before, the only read was a timer that started over at every return, so
/// new bugs did not show until the Refresh button was pressed.
@MainActor
final class ZentaoBoardReturnTests: XCTestCase {
    private func bugs(_ n: Int) -> [Ticket] { (1...n).map { boardBug("\($0)") } }
    private func taskId(_ key: String) -> String { zenTaoTicketId(accountId: "zt1", type: "task", id: key) }

    /// A product's bug board with `count` unresolved bugs, opened just now.
    private func bugBoard(_ count: Int) async -> BoardsEnv {
        let env = BoardsEnv()
        env.pages.script = ["unresolved": bugs(count)]
        env.state.openProduct(env.product())
        env.state.bugBoard.clearAll()
        await env.wait { ZentaoUIState.openingBugStreams(related: false).allSatisfy { env.state.bugStreams.views[$0]?.started == true } }
        return env
    }

    /// The Tasks board on a team of four whose last listed person is the reader ("thanh", written "Thanh" by ZenTao).
    /// Task 3 is theirs in the store already, and not yet in what ZenTao lists as their work.
    private func teamBoard() async -> BoardsEnv {
        let env = BoardsEnv(section: ZentaoSection.tasks, tickets: [boardTask("1", execution: "e1", assignee: "an"),
                                                                    boardTask("2", execution: "e1", assignee: "Thanh"),
                                                                    boardTask("3", execution: "e2", assignee: "Thanh")])
        env.pages.personWork = ["an": ZenTaoPersonWork(ids: [taskId("1")], total: 1, truncated: false),
                                "Thanh": ZenTaoPersonWork(ids: [taskId("2")], total: 1, truncated: false)]
        await env.wait { env.state.taskBoard.tickets.count == 3 }
        let people = ["an", "binh", "carol", "Thanh"].map { ZenTaoTeamMember(login: $0, name: $0) }
        env.state.openTeam(ZenTaoTeamGroup(id: "g1", accountId: "zt1", name: "Mobile", members: people), bugs: false)
        await env.wait { env.state.taskTeam?.isLoading == false }
        return env
    }

    // MARK: a product's or an execution's board

    func testComingBackToTheBugsBoardReadsItAgainAndWhatIsNewJoinsIt() async {
        let env = await bugBoard(3)
        let opened = env.pages.calls.count, now = Date()
        XCTAssertEqual(env.state.bugStreams.views[.unresolved]?.ids.count, 3)

        // Two bugs were filed while another place was on screen.
        env.pages.script = ["unresolved": bugs(5)]
        let back = await env.state.refreshBoardIfDue(bugs: true, after: 15, now: now.addingTimeInterval(60))
        XCTAssertTrue(back)
        XCTAssertEqual(env.state.bugStreams.views[.unresolved]?.ids.count, 5, "they are on the board without the Refresh button")
        let asked = env.pages.calls.dropFirst(opened)
        XCTAssertEqual(Set(asked.map(\.browseType)), Set(ZentaoUIState.openingBugStreams(related: false).map(\.code)), "each view on the board")
        XCTAssertTrue(asked.allSatisfy { $0.page == 1 }, "its first page alone: the board keeps its place")
        XCTAssertEqual(env.state.boardRead(bugs: true)?.failed, false)
    }

    /// The gap only keeps two reads from following each other: to and fro within seconds asks ZenTao once.
    func testAReturnRightAfterAReadAsksForNothing() async {
        let env = await bugBoard(3)
        let opened = env.pages.calls.count, now = Date()
        let atOnce = await env.state.refreshBoardIfDue(bugs: true, after: 15, now: now.addingTimeInterval(5))
        XCTAssertFalse(atOnce, "the board was opened five seconds ago")
        XCTAssertEqual(env.pages.calls.count, opened)

        let later = await env.state.refreshBoardIfDue(bugs: true, after: 15, now: now.addingTimeInterval(40))
        XCTAssertTrue(later)
        let read = env.pages.calls.count
        XCTAssertGreaterThan(read, opened)
        // That read counts as the last one: five seconds on, nothing is asked.
        let again = await env.state.refreshBoardIfDue(bugs: true, after: 15, now: now.addingTimeInterval(45))
        XCTAssertFalse(again)
        XCTAssertEqual(env.pages.calls.count, read)
        // The timer's turn does not look at the age of the last read.
        let timer = await env.state.refreshBoardIfDue(bugs: true, now: now.addingTimeInterval(46))
        XCTAssertTrue(timer)
        XCTAssertGreaterThan(env.pages.calls.count, read)
    }

    func testComingBackToTheTasksBoardReadsItAgain() async {
        let env = BoardsEnv(section: ZentaoSection.tasks)
        env.pages.script = ["wait": [boardTask("1"), boardTask("2")]]
        env.state.openExecution(env.execution())
        await env.wait { env.state.taskStreams.views.values.allSatisfy(\.started) }
        XCTAssertEqual(env.state.taskStreams.views[.notStarted]?.ids.count, 2)
        let opened = env.pages.calls.count, now = Date()
        let atOnce = await env.state.refreshBoardIfDue(bugs: false, after: 15, now: now.addingTimeInterval(2))
        XCTAssertFalse(atOnce)
        XCTAssertEqual(env.pages.calls.count, opened)

        env.pages.script = ["wait": [boardTask("1"), boardTask("2"), boardTask("3")]]
        let back = await env.state.refreshBoardIfDue(bugs: false, after: 15, now: now.addingTimeInterval(30))
        XCTAssertTrue(back)
        XCTAssertEqual(env.state.taskStreams.views[.notStarted]?.ids.count, 3)
        // The Bugs board, mounted behind, has its own time: it was never read.
        XCTAssertNil(env.state.boardAsked(bugs: true))
    }

    /// The Refresh button's read is a read like the others: a return just after it does not ask again.
    func testTheRefreshButtonCountsAsTheLastRead() async {
        let env = await bugBoard(3)
        env.state.boardAsks["bugs"] = Date().addingTimeInterval(-600)
        env.state.refreshByHand(bugs: true)
        await env.wait { !env.state.isRefreshing(bugs: true) }
        let read = env.pages.calls.count
        let asked = env.state.boardAsked(bugs: true)
        XCTAssertNotNil(asked)
        XCTAssertLessThan(Date().timeIntervalSince(asked ?? .distantPast), 5)
        let back = await env.state.refreshBoardIfDue(bugs: true, after: 15)
        XCTAssertFalse(back)
        XCTAssertEqual(env.pages.calls.count, read)
    }

    func testABoardWithNothingChosenAsksForNothing() async {
        let env = BoardsEnv()
        let read = await env.state.refreshBoardIfDue(bugs: true, after: 15)
        XCTAssertFalse(read)
        XCTAssertTrue(env.pages.calls.isEmpty)
        XCTAssertNil(env.state.boardAsked(bugs: true), "its opening is still to come")
        let tasks = await env.state.refreshBoardIfDue(bugs: false)
        XCTAssertFalse(tasks)
    }

    /// The return to the board, the return to the app and the timer can fall together: one read answers them all.
    func testTwoReadsOfTheSameBoardDoNotRunTogether() async {
        let env = await teamBoard()
        env.pages.personDelay = 60
        let before = env.pages.personCalls.count, later = Date().addingTimeInterval(60)
        async let first = env.state.refreshBoardIfDue(bugs: false, after: 15, now: later)
        async let second = env.state.refreshBoardIfDue(bugs: false, after: 15, now: later)
        let made = await [first, second]
        XCTAssertEqual(made.filter { $0 }.count, 1)
        XCTAssertEqual(env.pages.personCalls.count - before, 4, "each of the four people was asked once")
    }

    // MARK: picking again what the board shows

    /// The product picked again in the side list keeps its pages (`selectProduct`) - and is read for what is new.
    func testPickingTheOpenProductAgainReadsItAgain() async {
        let env = await bugBoard(3)
        let opened = env.pages.calls.count
        env.state.openProduct(env.product())
        await settle(env, ticks: 15)
        XCTAssertEqual(env.pages.calls.count, opened, "it opened a moment ago: nothing more to ask")

        env.state.boardAsks["bugs"] = Date().addingTimeInterval(-60)
        env.pages.script = ["unresolved": bugs(5)]
        env.state.openProduct(env.product())
        await env.wait { env.state.bugStreams.views[.unresolved]?.ids.count == 5 }
        XCTAssertEqual(env.state.bugStreams.views[.unresolved]?.ids.count, 5)
        XCTAssertTrue(env.pages.calls.dropFirst(opened).allSatisfy { $0.page == 1 })
    }

    func testPickingTheOpenExecutionAgainReadsItAgain() async {
        let env = BoardsEnv(section: ZentaoSection.tasks)
        env.pages.script = ["wait": [boardTask("1"), boardTask("2")]]
        env.state.openExecution(env.execution())
        await env.wait { env.state.taskStreams.views.values.allSatisfy(\.started) }
        let opened = env.pages.calls.count
        env.state.openExecution(env.execution())
        await settle(env, ticks: 15)
        XCTAssertEqual(env.pages.calls.count, opened, "it opened a moment ago")

        env.state.boardAsks["tasks"] = Date().addingTimeInterval(-60)
        env.pages.script = ["wait": [boardTask("1"), boardTask("2"), boardTask("3")]]
        env.state.openExecution(env.execution())
        await env.wait { env.state.taskStreams.views[.notStarted]?.ids.count == 3 }
        XCTAssertEqual(env.state.taskStreams.views[.notStarted]?.ids.count, 3)
    }

    /// A team took the place of the execution's own board for a while. Put away, the board under it is as it was
    /// when it was last read itself: it is read again, however lately the team was.
    func testPuttingATeamAwayReadsTheBoardUnderIt() async {
        let env = BoardsEnv(section: ZentaoSection.tasks)
        env.pages.script = ["wait": [boardTask("1"), boardTask("2")]]
        env.state.openExecution(env.execution())
        await env.wait { env.state.taskStreams.views.values.allSatisfy(\.started) }
        let group = ZenTaoTeamGroup(id: "g1", accountId: "zt1", name: "Mobile", members: ["an", "binh"].map { ZenTaoTeamMember(login: $0, name: $0) })
        env.state.openTeam(group, bugs: false)
        await env.wait { env.state.taskTeam?.isLoading == false }
        let opened = env.pages.calls.count
        // Put away at once: the execution's board was read a moment ago.
        env.state.closeTeam(bugs: false)
        await settle(env, ticks: 15)
        XCTAssertEqual(env.pages.calls.count, opened)

        // A minute on the team, read just now; a task was added to the execution meanwhile.
        env.state.openTeam(group, bugs: false)
        await env.wait { env.state.taskTeam?.isLoading == false }
        env.state.boardReads["tasks"] = ZentaoBoardRead(at: Date().addingTimeInterval(-60))
        XCTAssertLessThan(Date().timeIntervalSince(env.state.boardAsked(bugs: false) ?? .distantPast), 5, "the team's own read")
        env.pages.script = ["wait": [boardTask("1"), boardTask("2"), boardTask("3")]]
        env.state.closeTeam(bugs: false)
        await env.wait { env.state.taskStreams.views[.notStarted]?.ids.count == 3 }
        XCTAssertEqual(env.state.taskStreams.views[.notStarted]?.ids.count, 3)
    }

    /// Without a network nothing is asked: a read that cannot succeed would only tell the board it failed.
    func testNothingIsReadWhileTheMacHasNoNetwork() async {
        let env = await bugBoard(3)
        let opened = env.pages.calls.count
        env.state.boardAsks["bugs"] = Date().addingTimeInterval(-60)
        Connectivity.set(online: false)
        defer { Connectivity.set(online: true) }
        env.state.readAgainIfDue(bugs: true)
        await settle(env, ticks: 15)
        XCTAssertEqual(env.pages.calls.count, opened)
        XCTAssertEqual(env.state.boardRead(bugs: true)?.failed, false)

        Connectivity.set(online: true)
        env.state.readAgainIfDue(bugs: true)
        await env.wait { env.pages.calls.count > opened }
        XCTAssertGreaterThan(env.pages.calls.count, opened)
    }

    // MARK: a team's board

    func testOnATeamsBoardTheReadersOwnWorkIsReadFirst() async {
        let env = await teamBoard()
        XCTAssertEqual(Set(env.state.taskBoard.scoped.map(\.externalKey)), ["1", "2"])
        let now = Date()
        // Just opened: its people were all read a moment ago.
        let opened = env.pages.personCalls.count
        let atOnce = await env.state.refreshBoardIfDue(bugs: false, after: 15, first: "thanh", now: now.addingTimeInterval(5))
        XCTAssertFalse(atOnce)
        XCTAssertEqual(env.pages.personCalls.count, opened)

        // A task was handed to the reader meanwhile. Listed last of four, read three at a time, the reader used to be
        // asked for after one of the others had answered; now ZenTao is asked for their work first, and alone.
        env.pages.personWork["Thanh"] = ZenTaoPersonWork(ids: [taskId("2"), taskId("3")], total: 2, truncated: false)
        env.pages.personDelay = 60
        let back = await env.state.refreshBoardIfDue(bugs: false, after: 15, first: "thanh", now: now.addingTimeInterval(60))
        XCTAssertTrue(back)
        let asked = Array(env.pages.personCalls.dropFirst(opened))
        XCTAssertEqual(asked.first, "Thanh|false", "\(asked)")
        XCTAssertEqual(Set(asked.dropFirst()), ["an|false", "binh|false", "carol|false"], "then the others, each once: \(asked)")
        XCTAssertEqual(asked.count, 4)
        await env.wait { env.state.taskBoard.scoped.count == 3 }
        XCTAssertEqual(Set(env.state.taskBoard.scoped.map(\.externalKey)), ["1", "2", "3"])
        XCTAssertEqual(env.state.taskTeam?.failed, [], "a quiet read: the board never said it was loading")
    }

    func testTheReaderGoesFirstAndTheOthersKeepTheirOrder() {
        typealias S = ZentaoUIState
        XCTAssertEqual(S.readOrder(["an", "binh", "Thanh", "carol"], first: "thanh"), ["Thanh", "an", "binh", "carol"])
        XCTAssertEqual(S.readOrder(["thanh", "an"], first: "Thanh"), ["thanh", "an"], "already first")
        XCTAssertEqual(S.readOrder(["an", "binh"], first: "thanh"), ["an", "binh"], "not on this team")
        XCTAssertEqual(S.readOrder(["an", "binh"], first: nil), ["an", "binh"])
        XCTAssertEqual(S.readOrder(["an", "binh"], first: ""), ["an", "binh"])
        XCTAssertEqual(S.readOrder([], first: "thanh"), [])
    }

    /// Without the reader's login (or on a team they are not on) the round is as it was: everyone, three at a time.
    func testATeamWithoutTheReaderIsReadAsBefore() async {
        let env = await teamBoard()
        let opened = env.pages.personCalls.count
        await env.state.refreshTeam(bugs: false)
        XCTAssertEqual(env.pages.personCalls.dropFirst(opened).sorted(), ["Thanh|false", "an|false", "binh|false", "carol|false"])
        let again = env.pages.personCalls.count
        await env.state.refreshTeam(bugs: false, first: "somebody-else")
        XCTAssertEqual(env.pages.personCalls.dropFirst(again).sorted(), ["Thanh|false", "an|false", "binh|false", "carol|false"])
    }

    /// A team just opened is being read person by person: a return does not start a second round over the first.
    func testATeamBeingReadIsLeftToItsRound() async {
        let env = BoardsEnv(section: ZentaoSection.tasks)
        env.pages.personDelay = 80
        let people = ["an", "binh"].map { ZenTaoTeamMember(login: $0, name: $0) }
        env.state.openTeam(ZenTaoTeamGroup(id: "g1", accountId: "zt1", name: "Mobile", members: people), bugs: false)
        XCTAssertEqual(env.state.taskTeam?.isLoading, true)
        let read = await env.state.refreshBoardIfDue(bugs: false, now: Date().addingTimeInterval(600))
        XCTAssertFalse(read)
        await env.wait { env.state.taskTeam?.isLoading == false }
        XCTAssertEqual(env.pages.personCalls.sorted(), ["an|false", "binh|false"], "each person once")
    }

    // MARK: the section on screen

    /// The section as the app mounts it: kept alive behind another place (`KeepAlivePresence`), with the modifier
    /// that keeps its board current. Its window is never shown.
    private func mounted(_ env: BoardsEnv, bugs: Bool, presence: KeepAlivePresence) -> NSWindow {
        let host = NSHostingView(rootView: Color.clear.frame(width: 40, height: 40)
            .zentaoAutoRefresh(env.state, bugs: bugs, login: "thanh").environment(presence))
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 40, height: 40), styleMask: [.borderless], backing: .buffered, defer: false)
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        return window
    }

    /// Lets the view's tasks and the reads they start run.
    private func settle(_ env: BoardsEnv, ticks: Int = 40, until cond: @escaping @MainActor () -> Bool = { false }) async {
        for _ in 0..<ticks where !cond() { try? await Task.sleep(for: .milliseconds(10)) }
    }

    /// What the user reported: back on Bugs after a while elsewhere, the bugs filed meanwhile were not there.
    func testLeavingTheBugsSectionAndComingBackShowsTheBugsFiledMeanwhile() async {
        let env = await bugBoard(3)
        let presence = KeepAlivePresence(shown: true)
        let window = mounted(env, bugs: true, presence: presence)
        defer { window.contentView = nil }
        let opened = env.pages.calls.count
        await settle(env)
        XCTAssertEqual(env.pages.calls.count, opened, "the board has just opened: nothing more to ask")

        // Another place is on screen for a minute; two bugs are filed.
        presence.show(false)
        await settle(env)
        env.state.boardAsks["bugs"] = Date().addingTimeInterval(-60)
        env.pages.script = ["unresolved": bugs(5)]
        XCTAssertEqual(env.pages.calls.count, opened, "a board that is not on screen is not read")

        presence.show(true)
        await settle(env) { env.state.bugStreams.views[.unresolved]?.ids.count == 5 }
        XCTAssertEqual(env.state.bugStreams.views[.unresolved]?.ids.count, 5, "read at once, not at the timer's next turn")
        let back = env.pages.calls.count
        XCTAssertGreaterThan(back, opened)

        // To and fro again within seconds: the read just made is enough.
        presence.show(false)
        await settle(env)
        presence.show(true)
        await settle(env)
        XCTAssertEqual(env.pages.calls.count, back)
    }

    /// A click on the rail button of the board already on screen reads it again; behind another place it does not.
    func testClickingTheRailButtonOfTheBoardOnScreenReadsItAgain() async {
        let env = await bugBoard(3)
        let presence = KeepAlivePresence(shown: true)
        let window = mounted(env, bugs: true, presence: presence)
        defer { window.contentView = nil }
        await settle(env)
        let opened = env.pages.calls.count

        env.state.boardAsks["bugs"] = Date().addingTimeInterval(-60)
        env.pages.script = ["unresolved": bugs(4)]
        env.nav.noteCurrentPlaceTap()
        await settle(env) { env.state.bugStreams.views[.unresolved]?.ids.count == 4 }
        XCTAssertEqual(env.state.bugStreams.views[.unresolved]?.ids.count, 4)
        let read = env.pages.calls.count
        XCTAssertGreaterThan(read, opened)

        // The click was on another place's button (the chat's, say) while this board is kept behind it.
        presence.show(false)
        await settle(env)
        env.state.boardAsks["bugs"] = Date().addingTimeInterval(-60)
        env.nav.noteCurrentPlaceTap()
        await settle(env)
        XCTAssertEqual(env.pages.calls.count, read)
    }

    /// How long ZenTao is left alone between two reads of a board on screen, and what a return adds to it.
    func testAReturnReadsSoonerThanTheTimer() {
        XCTAssertEqual(ZentaoAutoRefresh.interval, .seconds(120))
        XCTAssertEqual(ZentaoAutoRefresh.resumeGap, 30)
        XCTAssertEqual(ZentaoAutoRefresh.returnGap, 15)
        XCTAssertEqual(ZentaoUIState.returnGap, ZentaoAutoRefresh.returnGap, "one gap for every way back to a board")
        XCTAssertLessThan(ZentaoAutoRefresh.returnGap, ZentaoAutoRefresh.resumeGap)
    }
}
