/// Not in the Flutter app.
import CoreDomain
import XCTest
@testable import FeatureChat

/// Taking the user's own messages back on its own (`ChatAutoRetract`): when a message's turn comes, what is tried
/// again, and what is given up and told.
final class ChatAutoRetractorTests: XCTestCase {
    private let key = ChatAutoRetract.key(accountId: "acc", chatGid: "g1")

    /// What was asked to be taken back, and what each try answers (the last answer repeats).
    private final class Server: @unchecked Sendable {
        let asked = Locked<[String]>([])
        private let answers: Locked<[Outcome<Void>]>
        init(_ answers: [Outcome<Void>] = [.success(())]) { self.answers = Locked(answers) }
        func retract(_ gid: String) -> Outcome<Void> {
            asked.with { $0.append(gid) }
            return answers.with { $0.count > 1 ? $0.removeFirst() : $0[0] }
        }
    }

    private func make(_ server: Server, delay: TimeInterval = 0.05, lastTry: TimeInterval = 0.4, retryEvery: TimeInterval = 0.05) -> ChatAutoRetractor {
        let retractor = ChatAutoRetractor(delay: delay, lastTry: lastTry, retryEvery: retryEvery) { _, gid in server.retract(gid) }
        retractor.setChats([key])
        return retractor
    }

    /// Waits until `done` (fails after 3 s).
    private func wait(_ what: String, file: StaticString = #filePath, line: UInt = #line, _ done: () -> Bool) async throws {
        for _ in 0..<300 {
            if done() { return }
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        XCTFail("timed out waiting for \(what)", file: file, line: line)
    }

    private func pause(_ seconds: TimeInterval) async throws { try await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000)) }

    func testTheDelayStaysInsideWhatTheServerTakesBack() {
        XCTAssertEqual(ChatAutoRetract.delay, 110)
        XCTAssertLessThan(ChatAutoRetract.delay, ChatAutoRetract.lastTry)
        XCTAssertLessThan(ChatAutoRetract.lastTry, RetractMessage.window)
    }

    /// The chats set to are kept with the app's settings, by account and chat; settings saved before have none.
    func testTheChatsSetToAreKeptWithTheSettings() throws {
        XCTAssertEqual(try JSONDecoder().decode(AppSettings.self, from: Data("{}".utf8)).chatAutoRetract, [])
        var settings = AppSettings()
        settings.chatAutoRetract = [key]
        let chat = ChatSettings(try JSONDecoder().decode(AppSettings.self, from: JSONEncoder().encode(settings)))
        XCTAssertTrue(chat.autoRetract(ChatConversation(accountId: "acc", gid: "g1", type: .group, name: "Team")))
        XCTAssertFalse(chat.autoRetract(ChatConversation(accountId: "acc", gid: "g2", type: .group, name: "Other")))
        XCTAssertFalse(chat.autoRetract(ChatConversation(accountId: "other", gid: "g1", type: .group, name: "Team")), "another account's chat of the same id")
        XCTAssertFalse(ChatSettings().autoRetract(ChatConversation(accountId: "acc", gid: "g1", type: .group, name: "Team")))
    }

    func testAMessageIsTakenBackOnceItsTurnComesAndNotBefore() async throws {
        let server = Server()
        let retractor = make(server, delay: 0.3)
        retractor.delivered(accountId: "acc", chatGid: "g1", messageGid: "m1")
        try await pause(0.1)
        XCTAssertEqual(server.asked.current, [], "its turn has not come")
        XCTAssertEqual(retractor.waitingCount, 1)
        try await wait("the message to be taken back") { server.asked.current == ["m1"] }
        try await wait("nothing to wait any more") { retractor.waitingCount == 0 }
        try await pause(0.15)
        XCTAssertEqual(server.asked.current, ["m1"], "taken back once")
    }

    func testAMessageToAChatNotSetToStays() async throws {
        let server = Server()
        let retractor = make(server)
        retractor.delivered(accountId: "acc", chatGid: "g2", messageGid: "m1")
        retractor.delivered(accountId: "other", chatGid: "g1", messageGid: "m2")
        XCTAssertEqual(retractor.waitingCount, 0)
        try await pause(0.2)
        XCTAssertEqual(server.asked.current, [])
    }

    func testTurningAChatOffKeepsWhatStillWaited() async throws {
        let server = Server()
        let retractor = make(server, delay: 0.15)
        retractor.delivered(accountId: "acc", chatGid: "g1", messageGid: "m1")
        retractor.setChats([])
        XCTAssertEqual(retractor.waitingCount, 0)
        try await pause(0.35)
        XCTAssertEqual(server.asked.current, [], "the message stays in the chat")
        // And a message sent after it was turned off is not taken back either.
        retractor.delivered(accountId: "acc", chatGid: "g1", messageGid: "m2")
        XCTAssertEqual(retractor.waitingCount, 0)
    }

    func testAMessageThatCouldNotBeTakenBackIsTriedAgain() async throws {
        let server = Server([.failure(.network("Chat is offline")), .failure(.network("Chat is offline")), .success(())])
        let retractor = make(server, lastTry: 2)
        let told = Locked<[ChatAutoRetractFailure]>([])
        let listening = Task { for await f in retractor.failures { told.with { $0.append(f) } } }
        retractor.delivered(accountId: "acc", chatGid: "g1", messageGid: "m1")
        try await wait("the third try") { server.asked.current.count == 3 }
        try await wait("nothing to wait any more") { retractor.waitingCount == 0 }
        try await pause(0.15)
        listening.cancel()
        XCTAssertEqual(server.asked.current, ["m1", "m1", "m1"], "no try after the one that worked")
        XCTAssertEqual(told.current, [], "taken back in time: nothing to tell")
    }

    func testAMessageNotTakenBackInTimeIsGivenUpAndTold() async throws {
        let server = Server([.failure(.network("Chat is offline"))])
        let retractor = make(server, lastTry: 0.25)
        let told = Locked<[ChatAutoRetractFailure]>([])
        let listening = Task { for await f in retractor.failures { told.with { $0.append(f) } } }
        try await pause(0.02)   // the listener is in place
        retractor.delivered(accountId: "acc", chatGid: "g1", messageGid: "m1")
        try await wait("the message to be given up") { !told.current.isEmpty }
        XCTAssertEqual(told.current, [ChatAutoRetractFailure(accountId: "acc", chatGid: "g1", messageGid: "m1", reason: "Chat is offline")])
        XCTAssertEqual(retractor.waitingCount, 0)
        XCTAssertGreaterThan(server.asked.current.count, 1, "tried again before giving up")
        let tries = server.asked.current.count
        try await pause(0.2)
        listening.cancel()
        XCTAssertEqual(server.asked.current.count, tries, "no try after the server's time is over")
        XCTAssertEqual(told.current.count, 1, "told once")
    }

    func testFlushTakesBackAtOnceWhatStillWaits() async throws {
        let server = Server()
        let retractor = make(server, delay: 60, lastTry: 70)
        retractor.delivered(accountId: "acc", chatGid: "g1", messageGid: "m1")
        retractor.delivered(accountId: "acc", chatGid: "g1", messageGid: "m2")
        await retractor.flush()
        XCTAssertEqual(server.asked.current.sorted(), ["m1", "m2"])
        XCTAssertEqual(retractor.waitingCount, 0)
        await retractor.flush()
        XCTAssertEqual(server.asked.current.count, 2, "nothing left for a second flush")
    }

    /// A flush that could not take a message back keeps trying it, as its own turn would have.
    func testAFlushThatFailsIsTriedAgain() async throws {
        let server = Server([.failure(.network("Chat is offline")), .success(())])
        let retractor = make(server, delay: 60, lastTry: 70)
        retractor.delivered(accountId: "acc", chatGid: "g1", messageGid: "m1")
        await retractor.flush()
        XCTAssertEqual(server.asked.current, ["m1", "m1"])
        XCTAssertEqual(retractor.waitingCount, 0)
    }
}
