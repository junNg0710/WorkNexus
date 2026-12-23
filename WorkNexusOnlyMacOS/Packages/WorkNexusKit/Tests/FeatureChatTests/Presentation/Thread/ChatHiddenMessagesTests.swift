/// Not in the Flutter app: a message hidden on this Mac stays hidden until its eye shows it again.
import CoreDomain
import XCTest
@testable import FeatureChat

@MainActor
final class ChatHiddenMessagesTests: XCTestCase {
    private func defaults() -> UserDefaults {
        let name = "hidden-\(UUID().uuidString)"
        let d = UserDefaults(suiteName: name)!
        addTeardownBlock { d.removePersistentDomain(forName: name) }
        return d
    }

    func testAHiddenMessageStaysHiddenInTheChatOpenedAgainUntilShown() {
        let d = defaults()
        let m = Make.message("m1", content: .text("secret"), serverId: 5)
        let first = ChatThreadState(accountId: "a", chat: Make.chat("g"))
        first.keepHiddenMessages(in: ChatHiddenMessages(accountId: "a", defaults: d))
        first.setHidden(m, true)
        XCTAssertTrue(first.isHidden(m))

        let again = ChatThreadState(accountId: "a", chat: Make.chat("g"))
        again.keepHiddenMessages(in: ChatHiddenMessages(accountId: "a", defaults: d))
        XCTAssertTrue(again.isHidden(m), "kept on this Mac")
        again.setHidden(m, false)
        XCTAssertFalse(again.isHidden(m))
        XCTAssertTrue(ChatHiddenMessages(accountId: "a", defaults: d).all.isEmpty)
        XCTAssertTrue(ChatHiddenMessages(accountId: "b", defaults: d).all.isEmpty, "per account")
    }

    func testTheMenuOffersToShowWhatIsHidden() {
        let state = ChatThreadState(accountId: "a", chat: Make.chat("g"))
        let model = MessageTimelineModel(state: state, services: ChatServices(chat: StubChatRepository()))
        let ctx = ThreadContext(model: model, actions: ChatThreadActions())
        let m = Make.message("m1", content: .text("hi"), serverId: 5)
        let hide = ctx.actions(for: m, settings: ChatSettings(), inThread: false).first { $0.id == "hide" }
        XCTAssertEqual(hide?.title, L.hideMessage)
        hide?.run()
        XCTAssertTrue(state.isHidden(m))
        XCTAssertEqual(ctx.actions(for: m, settings: ChatSettings(), inThread: false).first { $0.id == "hide" }?.title, L.showMessage)
    }
}
