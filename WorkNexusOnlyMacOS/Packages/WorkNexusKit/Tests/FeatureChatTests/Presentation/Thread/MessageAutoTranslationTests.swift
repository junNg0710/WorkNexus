import CoreDomain
import XCTest
@testable import FeatureChat

/// A chat set to translate what it shows: the messages on screen are translated on their own, quietly.
@MainActor
final class MessageAutoTranslationTests: XCTestCase {
    /// Keeps a translation per message and language, as the database does. Asked from several tasks at once.
    private final class Store: MessageTranslationRepository, @unchecked Sendable {
        private let lock = NSLock()
        private var rows: [String: ChatMessageTranslation] = [:]
        subscript(key: String) -> ChatMessageTranslation? {
            get { lock.withLock { rows[key] } }
            set { lock.withLock { rows[key] = newValue } }
        }
        func find(accountId: String, gid: String, targetLang: String) async -> Outcome<ChatMessageTranslation?> { .success(self["\(gid)|\(targetLang)"]) }
        func watch(accountId: String, gid: String, targetLang: String) -> AsyncStream<ChatMessageTranslation?> { AsyncStream { $0.finish() } }
        func setVisible(accountId: String, gid: String, targetLang: String, visible: Bool) async -> Outcome<Void> {
            lock.withLock { rows["\(gid)|\(targetLang)"]?.visible = visible }
            return .success(())
        }
        func save(_ t: ChatMessageTranslation) async -> Outcome<Void> { self["\(t.gid)|\(t.targetLang)"] = t; return .success(()) }
    }

    /// Answers "<lang>: <text>" and notes what it was asked, in order. Asked from several tasks at once.
    private final class Translator: ChatTextTranslator, @unchecked Sendable {
        private let lock = NSLock()
        private var texts: [String] = []
        private var failing = false, echoing = false
        var asked: [String] { lock.withLock { texts } }
        var fails: Bool { get { lock.withLock { failing } } set { lock.withLock { failing = newValue } } }
        var echoes: Bool { get { lock.withLock { echoing } } set { lock.withLock { echoing = newValue } } }
        func translateText(key: String, text: String, targetLang: String, model: String?) async -> Outcome<(text: String, model: String?)> {
            let (fails, echoes) = lock.withLock { texts.append(text); return (failing, echoing) }
            if fails { return .failure(.network("offline")) }
            return .success((echoes ? text : "\(targetLang): \(text)", "m1"))
        }
    }

    private struct Setup {
        let auto: MessageAutoTranslation, controller: MessageTranslationController, store: Store, translator: Translator
    }

    private func setup(_ messages: [ChatMessage], ready: Bool = true, now: @escaping () -> Date = { Make.t0 }) -> Setup {
        let store = Store(), translator = Translator()
        var services = ChatServices(chat: StubChatRepository(), translations: store, translator: translator)
        services.translatorReady = { ready }
        let controller = MessageTranslationController(services: services)
        let auto = MessageAutoTranslation(controller: controller, language: { _ in "en" }, now: now) { ids in messages.filter { ids.contains($0.gid) } }
        return Setup(auto: auto, controller: controller, store: store, translator: translator)
    }

    private func text(_ s: Setup, _ gid: String) -> String? {
        if case .done(let t) = s.controller.entries[gid] { t.text } else { nil }
    }

    private func settled(_ s: Setup, _ done: @escaping @MainActor () -> Bool) async {
        for _ in 0..<200 where !done() { try? await Task.sleep(for: .milliseconds(5)) }
    }

    private let theirs = Make.message("a", content: .text("good morning team")), later = Make.message("b", content: .text("the build is ready"))
    private let mine = Make.message("c", content: .text("thanks a lot"), mine: true)

    func testWhatIsOnScreenIsTranslatedNewestFirstAndNotTheUsersOwn() async {
        let oldest = Make.message("o", content: .text("see you all on monday"))
        let s = setup([oldest, theirs, later, mine])
        s.auto.set(rule: ChatAutoTranslate(lang: "vi"), model: "")
        s.auto.showing(["o", "a", "b", "c"])
        await s.auto.take()
        await settled(s) { s.controller.hasDone("o") && s.controller.hasDone("a") && s.controller.hasDone("b") }
        XCTAssertEqual(text(s, "a"), "vi: good morning team")
        // Two at a time: the two newest go first, in either order, and the oldest waits for one of them.
        XCTAssertEqual(Set(s.translator.asked.prefix(2)), ["the build is ready", "good morning team"])
        XCTAssertEqual(s.translator.asked.last, "see you all on monday", "the newest messages first")
        XCTAssertFalse(s.controller.isShown("c"), "the user's own message is left alone")
        XCTAssertEqual(s.controller.chatLang, "vi")
        await s.auto.take()
        XCTAssertEqual(s.translator.asked.count, 3, "a message is looked at once")
    }

    func testTheUsersOwnMessagesAreTranslatedWhenTheRuleSaysSo() async {
        let s = setup([mine])
        s.auto.set(rule: ChatAutoTranslate(lang: "vi", own: true), model: "")
        s.auto.showing(["c"])
        await s.auto.take()
        await settled(s) { s.controller.hasDone("c") }
        XCTAssertEqual(text(s, "c"), "vi: thanks a lot")
    }

    func testWithNoRuleNothingIsTranslated() async {
        let s = setup([theirs])
        s.auto.showing(["a"])
        await s.auto.take()
        try? await Task.sleep(for: .milliseconds(30))
        XCTAssertTrue(s.translator.asked.isEmpty)
        XCTAssertFalse(s.controller.isShown("a"))
    }

    func testAStoredTranslationShowsWithoutAskingAndAHiddenOneStaysHidden() async {
        let s = setup([theirs, later])
        s.store["a|vi"] = ChatMessageTranslation(accountId: "a", gid: "a", targetLang: "vi", text: "chào cả nhà", createdAt: Make.t0, visible: true)
        s.store["b|vi"] = ChatMessageTranslation(accountId: "a", gid: "b", targetLang: "vi", text: "bản build xong rồi", createdAt: Make.t0, visible: false)
        s.auto.set(rule: ChatAutoTranslate(lang: "vi"), model: "")
        s.auto.showing(["a", "b"])
        await s.auto.take()
        await settled(s) { s.controller.hasDone("a") }
        XCTAssertEqual(text(s, "a"), "chào cả nhà")
        XCTAssertFalse(s.controller.isShown("b"), "a translation the user hid stays hidden")
        XCTAssertTrue(s.translator.asked.isEmpty)
    }

    func testNothingIsShownWhenTranslatingIsNotSetUpOrSaysTheSame() async {
        let off = setup([theirs], ready: false)
        off.auto.set(rule: ChatAutoTranslate(lang: "vi"), model: "")
        off.auto.showing(["a"])
        await off.auto.take()
        try? await Task.sleep(for: .milliseconds(30))
        XCTAssertTrue(off.translator.asked.isEmpty, "no translator set up: nothing is asked, and no dialog either")
        XCTAssertFalse(off.controller.isShown("a"))

        let same = setup([theirs])
        same.translator.echoes = true
        same.auto.set(rule: ChatAutoTranslate(lang: "vi"), model: "")
        same.auto.showing(["a"])
        await same.auto.take()
        await settled(same) { same.translator.asked.count == 1 && !same.controller.isShown("a") }
        XCTAssertFalse(same.controller.isShown("a"), "a translation that says the same is not shown")
        XCTAssertEqual(same.store["a|vi"]?.visible, false)
    }

    func testFailuresShowNothingAndStopItForAWhile() async {
        var clock = Make.t0
        let messages = (0..<6).map { Make.message("m\($0)", content: .text("message number \($0) here")) }
        let s = setup(messages, now: { clock })
        s.translator.fails = true
        s.auto.set(rule: ChatAutoTranslate(lang: "vi"), model: "")
        s.auto.showing(Set(messages.map(\.gid)))
        await s.auto.take()
        await settled(s) { s.translator.asked.count >= MessageAutoTranslation.failuresBeforeRest }
        try? await Task.sleep(for: .milliseconds(30))
        let asked = s.translator.asked.count
        XCTAssertLessThanOrEqual(asked, MessageAutoTranslation.failuresBeforeRest + MessageAutoTranslation.parallel - 1)
        XCTAssertTrue(s.controller.entries.isEmpty, "no error under every message")
        await s.auto.take()
        try? await Task.sleep(for: .milliseconds(30))
        XCTAssertEqual(s.translator.asked.count, asked, "resting: nothing more is asked")
        // After the rest it tries again, what failed too.
        clock = clock.addingTimeInterval(MessageAutoTranslation.rest + 1)
        s.translator.fails = false
        await s.auto.take()
        await settled(s) { messages.allSatisfy { s.controller.hasDone($0.gid) } }
        XCTAssertTrue(messages.allSatisfy { s.controller.hasDone($0.gid) })
    }

    func testAnotherLanguageTranslatesWhatIsOnScreenAgain() async {
        let s = setup([theirs])
        s.auto.set(rule: ChatAutoTranslate(lang: "vi"), model: "")
        s.auto.showing(["a"])
        await s.auto.take()
        await settled(s) { s.controller.hasDone("a") }
        s.auto.set(rule: ChatAutoTranslate(lang: "zh"), model: "")
        await s.auto.take()
        await settled(s) { self.text(s, "a") == "zh: good morning team" }
        XCTAssertEqual(text(s, "a"), "zh: good morning team")
        XCTAssertEqual(s.store["a|vi"]?.visible, false, "only one translation shows under a message")
    }
}
