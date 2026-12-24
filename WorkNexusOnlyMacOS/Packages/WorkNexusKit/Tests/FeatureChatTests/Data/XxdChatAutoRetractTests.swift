/// Not in the Flutter app.
import CoreDomain
import XCTest
@testable import FeatureChat

/// The repository takes back, on its own, what is sent from here to a chat set to (`ChatAutoRetract`), against a fake
/// xxd server.
final class XxdChatAutoRetractTests: RepositoryTestCase {
    override var autoRetractTiming: XxdChatRepository.AutoRetractTiming {
        XxdChatRepository.AutoRetractTiming(delay: 0.15, lastTry: 0.6, retryEvery: 0.05)
    }

    private let team = ChatAutoRetract.key(accountId: acc, chatGid: "g1")
    /// Whether the server takes a message back when asked, or answers that it is too late.
    private let accepts = Locked(true)

    /// The server answers `messageretract` as xxd does: the stored message, emptied and deleted.
    private func serverAnswersRetract() {
        let sent = Locked<[String: JSONObject]>([:]), accepts = accepts
        server.onRequest = { [prev = server.onRequest] req in
            switch req["method"]?.string {
            case "messagesend":
                let reply = prev?(req)
                for m in reply?["data"]?.array ?? [] { if let o = m.object, let gid = o["gid"]?.string { sent.with { $0[gid] = o } } }
                return reply
            case "messageretract":
                guard accepts.current, let gid = req["params"]?[0]?[0]?["gid"]?.string, var o = sent.current[gid] else {
                    return ["method": "messageretract", "rid": req["rid"] ?? .null, "result": "fail", "message": "Too late"]
                }
                o["deleted"] = true; o["content"] = ""
                return ["method": "messageretract", "rid": req["rid"] ?? .null, "result": "success", "data": .object(o)]
            default: return prev?(req)
            }
        }
    }

    private func sendToTeam(_ text: String) async throws -> String {
        let result = await repo.sendText(accountId: acc, chatGid: "g1", text: text, replyToId: nil, markdown: false)
        XCTAssertNotNil(result.value)
        let list = try await eventually(repo.watchMessages(accountId: acc, chatGid: "g1")) { $0.contains { $0.isMine && $0.serverId != nil } }
        return try XCTUnwrap(list.last { $0.isMine }?.gid)
    }

    private func retractedGids() -> [String] { server.requests("messageretract").compactMap { $0["params"]?[0]?[0]?["gid"]?.string } }

    func testAMessageSentToAChatSetToIsTakenBackOnItsOwn() async throws {
        try await connectAndWait()
        serverAnswersRetract()
        repo.setAutoRetract(chats: [team])
        let gid = try await sendToTeam("gone soon")
        XCTAssertEqual(retractedGids(), [], "its turn has not come")
        _ = try await eventually(repo.watchMessages(accountId: acc, chatGid: "g1")) { $0.contains { $0.gid == gid && $0.deleted } }
        XCTAssertEqual(retractedGids(), [gid])
    }

    func testAMessageSentToAnotherChatStays() async throws {
        try await connectAndWait()
        serverAnswersRetract()
        repo.setAutoRetract(chats: [ChatAutoRetract.key(accountId: acc, chatGid: "31&40")])
        let gid = try await sendToTeam("stays")
        try await Task.sleep(nanoseconds: 400_000_000)
        XCTAssertEqual(retractedGids(), [])
        var messages: [ChatMessage] = []
        for await m in repo.watchMessages(accountId: acc, chatGid: "g1") { messages = m; break }
        XCTAssertEqual(messages.first { $0.gid == gid }?.deleted, false)
    }

    /// Taken back by hand (or to change it) before its turn: the server is not asked a second time.
    func testAMessageTakenBackByHandIsNotAskedForAgain() async throws {
        try await connectAndWait()
        serverAnswersRetract()
        repo.setAutoRetract(chats: [team])
        let gid = try await sendToTeam("changed my mind")
        let byHand = await repo.retract(accountId: acc, messageGid: gid)
        XCTAssertNotNil(byHand.value)
        try await Task.sleep(nanoseconds: 400_000_000)
        XCTAssertEqual(retractedGids(), [gid])
    }

    func testAMessageTheServerNoLongerTakesBackIsTold() async throws {
        try await connectAndWait()
        serverAnswersRetract()
        accepts.with { $0 = false }
        repo.setAutoRetract(chats: [team])
        let failures = repo.watchAutoRetractFailures()
        let gid = try await sendToTeam("too late")
        let failure = try await eventually(failures) { _ in true }
        XCTAssertEqual(failure, ChatAutoRetractFailure(accountId: acc, chatGid: "g1", messageGid: gid, reason: "Too late"))
        XCTAssertGreaterThan(retractedGids().count, 1, "tried again while the server might still take it")
        var messages: [ChatMessage] = []
        for await m in repo.watchMessages(accountId: acc, chatGid: "g1") { messages = m; break }
        XCTAssertEqual(messages.first { $0.gid == gid }?.deleted, false, "it stays in the chat")
    }

    /// The app quits (or the Mac goes to sleep) before the message's turn: it is taken back now.
    func testFlushTakesBackAMessageBeforeItsTurn() async throws {
        try await connectAndWait()
        serverAnswersRetract()
        repo.setAutoRetract(chats: [team])
        let gid = try await sendToTeam("quitting")
        await repo.flushAutoRetract()
        XCTAssertEqual(retractedGids(), [gid])
        _ = try await eventually(repo.watchMessages(accountId: acc, chatGid: "g1")) { $0.contains { $0.gid == gid && $0.deleted } }
    }
}
