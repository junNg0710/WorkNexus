/// Not in the Flutter app: changing a message just sent goes as taking it back and sending the new text.
import CoreDomain
import XCTest
@testable import FeatureChat

private final class Repo: StubChatRepository, @unchecked Sendable {
    var calls: [String] = []
    var retractWorks = true
    override func retract(accountId: String, messageGid: String) async -> Outcome<Void> {
        calls.append("retract \(messageGid)")
        return retractWorks ? .success(()) : .failure(.unexpected("too late"))
    }
    override func sendText(accountId: String, chatGid: String, text: String, replyToId: Int?, markdown: Bool) async -> Outcome<Void> {
        calls.append("send \(text) reply:\(replyToId.map(String.init) ?? "-")")
        return .success(())
    }
}

@MainActor
final class ComposerEditTests: XCTestCase {
    private func setUp(_ repo: Repo) -> (ChatThreadState, ChatComposerController) {
        let state = ChatThreadState(accountId: "a", chat: ShellMake.chat("edit-\(UUID().uuidString)"))
        let controller = ChatComposerController(state: state)
        controller.services = ChatServices(chat: repo, translations: nil, translator: nil)
        return (state, controller)
    }

    private func mine(_ text: String, replyTo: Int? = nil, at: Date = Date()) -> ChatMessage {
        Make.message("m1", chat: "g", sender: 1, at: at, content: .text(text), mine: true, serverId: 9, replyTo: replyTo)
    }

    private func settle(_ repo: Repo, count: Int) async {
        for _ in 0..<50 where repo.calls.count < count { try? await Task.sleep(for: .milliseconds(20)) }
    }

    func testOnlyOwnRecentTextsCanBeEdited() {
        let state = ChatThreadState(accountId: "a", chat: ShellMake.chat("g"))
        state.beginEdit(Make.message(content: .text("theirs"), serverId: 5))
        XCTAssertNil(state.editing, "someone else's message")
        state.beginEdit(Make.message(content: .emoji("👍"), mine: true, serverId: 5))
        XCTAssertNil(state.editing, "not a text")
        let quoted = Make.message("q", content: .text("question"), serverId: 3)
        state.beginEdit(mine("hello", replyTo: 3), quoted: quoted)
        XCTAssertEqual(state.editing?.gid, "m1")
        XCTAssertEqual(state.replyDraft?.gid, "q", "it answers the same message again")
    }

    func testSendingTheChangeTakesTheMessageBackThenSendsTheNewText() async {
        let repo = Repo(), (state, controller) = setUp(repo)
        controller.model.insertText("draft typed before")
        state.beginEdit(mine("helo"))
        controller.editingChanged(state.editing)
        XCTAssertEqual(controller.model.text, "helo", "the message's text takes the input's place")
        controller.model.clear(); controller.model.insertText("hello")
        controller.send()
        await settle(repo, count: 2)
        XCTAssertEqual(repo.calls, ["retract m1", "send hello reply:-"])
        XCTAssertNil(state.editing)
        XCTAssertEqual(controller.model.text, "draft typed before", "what was typed before comes back")
    }

    func testNothingGoesWhenNothingChanged() async {
        let repo = Repo(), (state, controller) = setUp(repo)
        state.beginEdit(mine("same"))
        controller.editingChanged(state.editing)
        controller.send()
        try? await Task.sleep(for: .milliseconds(100))
        XCTAssertEqual(repo.calls, [])
        XCTAssertNil(state.editing)
        XCTAssertEqual(controller.model.text, "")
    }

    func testTooLateKeepsTheTextAndSendsNothing() async {
        let repo = Repo(), (state, controller) = setUp(repo)
        repo.retractWorks = false
        state.beginEdit(mine("old"))
        controller.editingChanged(state.editing)
        controller.model.clear(); controller.model.insertText("new")
        controller.send()
        await settle(repo, count: 1)
        try? await Task.sleep(for: .milliseconds(50))
        XCTAssertEqual(repo.calls, ["retract m1"])
        XCTAssertEqual(controller.model.text, "new")
        XCTAssertEqual(controller.error, L.editTooLate)
        XCTAssertNil(state.editing, "the next send goes as a new message")
    }

    func testEscapeDropsTheChange() {
        let repo = Repo(), (state, controller) = setUp(repo)
        state.beginEdit(mine("text"))
        controller.editingChanged(state.editing)
        XCTAssertTrue(controller.handle(.escape))
        XCTAssertNil(state.editing)
        XCTAssertEqual(controller.model.text, "")
    }
}
