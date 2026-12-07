import CoreDomain
import XCTest
@testable import FeatureChat

/// A timeline repository whose newest page can grow while the chat is open, as messages come in.
private final class ArrivingRepo: TimelineRepo, @unchecked Sendable {
    private var live: AsyncStream<[ChatMessage]>.Continuation?
    private var limit = 50

    override func watchMessages(accountId: String, chatGid: String, limit: Int, reactions: Bool) -> AsyncStream<[ChatMessage]> {
        self.limit = limit
        let page = Array(all.suffix(limit))
        return AsyncStream { c in c.yield(page); self.live = c }
    }

    /// Messages `gids` come in, from `sender`.
    func arrive(_ gids: [String], sender: Int = 7) {
        let next = all.count
        all += gids.enumerated().map { i, gid in
            Make.message(gid, sender: sender, at: Make.t0.addingTimeInterval(Double(next + i + 1) * 60), serverId: next + i + 1, index: next + i + 1)
        }
        live?.yield(Array(all.suffix(limit)))
    }
}

/// The new-messages line and the button over the bottom of the list.
@MainActor
final class MessageTimelineNewSinceTests: XCTestCase {
    private func make(_ repo: ArrivingRepo, unread: Int = 0) -> (MessageTimelineModel, Task<Void, Never>) {
        let state = ChatThreadState(accountId: "a", chat: Make.chat("g", unread: unread))
        state.selfUserId = 1
        let model = MessageTimelineModel(state: state, services: ChatServices(chat: repo))
        MessageTimelineModel.newSinceStays = .seconds(60)
        return (model, Task { await model.run() })
    }

    private func eventually(_ what: String, _ cond: @MainActor () -> Bool) async {
        let end = Date().addingTimeInterval(3)
        while !cond(), Date() < end { try? await Task.sleep(for: .milliseconds(10)) }
        XCTAssertTrue(cond(), "timed out waiting for \(what)")
    }

    private func lineAbove(_ model: MessageTimelineModel) -> String? {
        guard let at = model.rows.firstIndex(where: { $0.item == .newSince }), at + 1 < model.rows.count else { return nil }
        return model.rows[at + 1].item.message?.gid
    }

    func testMessagesMissedWhileUpDrawALineAboveTheFirstOfThem() async {
        let repo = ArrivingRepo(count: 5)
        let (model, task) = make(repo)
        defer { task.cancel() }
        await eventually("first page") { model.loaded }
        repo.arrive(["seen"])
        await eventually("arrived at the bottom") { model.messages.last?.gid == "seen" }
        XCTAssertNil(model.newSince, "no line for a message read as it came in")

        model.away = true
        repo.arrive(["n1", "n2"])
        await eventually("two missed") { model.unseen == 2 }
        repo.arrive(["n3"])
        await eventually("three missed") { model.unseen == 3 }
        XCTAssertEqual(lineAbove(model), "n1", "the line stays above the first one missed")

        model.away = false
        XCTAssertEqual(model.unseen, 0)
        XCTAssertEqual(lineAbove(model), "n1", "back at the bottom the line still shows where the new ones start")

        model.away = true
        repo.arrive(["m1"])
        await eventually("missed again") { model.unseen == 1 }
        XCTAssertEqual(lineAbove(model), "m1", "the next message missed starts a new line")
    }

    func testOwnMessageTakesTheLineAway() async {
        let repo = ArrivingRepo(count: 5)
        let (model, task) = make(repo)
        defer { task.cancel() }
        await eventually("first page") { model.loaded }
        model.away = true
        repo.arrive(["n1"])
        await eventually("line") { model.newSince == "n1" }
        repo.arrive(["mine"], sender: 1)
        await eventually("own message") { model.messages.last?.gid == "mine" }
        XCTAssertNil(model.newSince)
        XCTAssertFalse(model.rows.contains { $0.item == .newSince })
        XCTAssertEqual(model.scrollRequest?.target, .bottom)
    }

    func testTheButtonGoesToTheFirstMissedMessageThenToTheNewest() async {
        let repo = ArrivingRepo(count: 5)
        let (model, task) = make(repo)
        defer { task.cancel() }
        await eventually("first page") { model.loaded }
        model.away = true
        repo.arrive(["n1", "n2"])
        await eventually("missed") { model.unseen == 2 }

        model.showNew()
        XCTAssertEqual(model.scrollRequest?.target, .newSince)
        XCTAssertEqual(model.unseen, 0, "taken to them, they count as seen")
        XCTAssertEqual(model.newSince, "n1")

        model.showNew()
        XCTAssertEqual(model.scrollRequest?.target, .bottom)
    }

    func testTheButtonWithNothingMissedGoesToTheNewest() async {
        let repo = ArrivingRepo(count: 5)
        let (model, task) = make(repo)
        defer { task.cancel() }
        await eventually("first page") { model.loaded }
        model.away = true
        model.showNew()
        XCTAssertEqual(model.scrollRequest?.target, .bottom)
    }

    func testTheLineGlidesOnlyWhenItIsOnScreen() {
        let request = ChatScrollRequest(target: .newSince)
        XCTAssertTrue(request.animates(onScreen: ["#new"]))
        XCTAssertFalse(request.animates(onScreen: ["m1"]))
    }

    func testTheLineGoesAWhileAfterTheReaderIsBackAtTheNewest() async {
        let repo = ArrivingRepo(count: 5)
        let (model, task) = make(repo)
        defer { task.cancel() }
        MessageTimelineModel.newSinceStays = .milliseconds(150)
        await eventually("first page") { model.loaded }
        model.away = true
        repo.arrive(["n1"])
        await eventually("line") { model.newSince == "n1" }
        try? await Task.sleep(for: .milliseconds(300))
        XCTAssertEqual(model.newSince, "n1", "no clock runs while the reader is up in the history")

        model.away = false
        XCTAssertEqual(model.newSince, "n1", "still there right after coming down")
        model.away = true
        try? await Task.sleep(for: .milliseconds(300))
        XCTAssertEqual(model.newSince, "n1", "scrolling up again stops the clock")

        model.away = false
        await eventually("line gone") { model.newSince == nil }
        XCTAssertFalse(model.rows.contains { $0.item == .newSince })
    }

    func testLeavingTheChatTakesTheLineAway() async {
        let repo = ArrivingRepo(count: 5)
        let (model, task) = make(repo)
        defer { task.cancel() }
        await eventually("first page") { model.loaded }
        model.away = true
        repo.arrive(["n1"])
        await eventually("line") { model.newSince == "n1" }
        model.dropNewSince()
        XCTAssertNil(model.newSince)
        XCTAssertFalse(model.rows.contains { $0.item == .newSince })
    }

    func testAChatOpenedWithUnreadMessagesHasTheLineAboveTheFirstOfThem() async {
        let repo = ArrivingRepo(count: 5)
        let (model, task) = make(repo, unread: 2)
        defer { task.cancel() }
        await eventually("line") { model.newSince != nil }
        XCTAssertEqual(lineAbove(model), "m4")
        XCTAssertEqual(model.unseen, 0, "unread is not missed: the button stays away at the bottom")
    }

    func testOwnMessagesAreNotCountedAsUnread() async {
        let repo = ArrivingRepo(count: 5)
        repo.all[4] = Make.message("m5", sender: 1, at: repo.all[4].sentAt, serverId: 5, index: 5)
        let (model, task) = make(repo, unread: 2)
        defer { task.cancel() }
        await eventually("line") { model.newSince != nil }
        XCTAssertEqual(model.newSince, "m3")
    }

    func testNoLineWhenTheFirstUnreadIsNotLoaded() async {
        let repo = ArrivingRepo(count: 5)
        let (model, task) = make(repo, unread: 9)
        defer { task.cancel() }
        await eventually("first page") { model.loaded }
        XCTAssertNil(model.newSince)
    }

    func testTheUnreadCountIsTakenAsTheChatOpensNotAsItsMessagesLoad() async {
        let repo = ArrivingRepo(count: 5)
        let state = ChatThreadState(accountId: "a", chat: Make.chat("g", unread: 2))
        state.selfUserId = 1
        // Marked read before the first page is in (the refresh that marks it read was quicker).
        state.chat = Make.chat("g", unread: 0)
        let model = MessageTimelineModel(state: state, services: ChatServices(chat: repo))
        MessageTimelineModel.newSinceStays = .seconds(60)
        let task = Task { await model.run() }
        defer { task.cancel() }
        await eventually("line") { model.newSince != nil }
        XCTAssertEqual(lineAbove(model), "m4")
    }

    func testTheLineWaitsForTheFirstUnreadMessageToLoad() async {
        let repo = ArrivingRepo(count: 5)
        let (model, task) = make(repo, unread: 7)
        defer { task.cancel() }
        await eventually("first page") { model.loaded }
        XCTAssertNil(model.newSince, "only five of the seven are in")
        repo.arrive(["n1", "n2"])
        await eventually("line") { model.newSince != nil }
        XCTAssertEqual(model.newSince, "m1")
        XCTAssertEqual(model.state.unreadOnArrival, 0, "placed once")
    }

    func testLeavingTheChatForgetsItsUnreadCount() async {
        let repo = ArrivingRepo(count: 5)
        let (model, task) = make(repo, unread: 9)
        defer { task.cancel() }
        await eventually("first page") { model.loaded }
        model.state.isOnScreen = false
        XCTAssertEqual(model.state.unreadOnArrival, 0)
    }

    func testBackOnScreenWithUnreadMessagesShowsTheLine() async {
        let repo = ArrivingRepo(count: 5)
        let (model, task) = make(repo)
        defer { task.cancel() }
        await eventually("first page") { model.loaded }
        XCTAssertNil(model.newSince)
        model.state.isOnScreen = false
        model.state.chat = Make.chat("g", unread: 1)
        model.state.isOnScreen = true
        XCTAssertEqual(model.newSince, "m5")
    }
}
