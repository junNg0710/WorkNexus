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

    /// Whichever app sent it, and whoever: the picture is hidden with nothing done, and stays shown once its eye is used.
    func testASignalStickerArrivesHiddenUntilShown() {
        let d = defaults()
        func picture(_ gid: String, _ name: String, side: Int, mine: Bool = false) -> ChatMessage {
            var m = Make.message(gid, content: .image(ImageContent(fileId: 2, name: name, size: 1, time: 1, width: side, height: side)), serverId: 5)
            m.isMine = mine
            return m
        }
        let mac = picture("mac", SignalStickerFile.release, side: 128, mine: true), flutter = picture("flutter", SignalStickerFile.release, side: 256)
        let state = ChatThreadState(accountId: "a", chat: Make.chat("g"))
        state.keepHiddenMessages(in: ChatHiddenMessages(accountId: "a", defaults: d))
        XCTAssertTrue(state.isHidden(mac))
        XCTAssertTrue(state.isHidden(flutter))
        XCTAssertTrue(state.isHidden(picture("demo", SignalStickerFile.demo.uppercased(), side: 256)))
        XCTAssertTrue(state.isHidden(picture("picked", StickerFileName.of(SignalStickerFile.picked), side: 128)), "from the sticker panel")
        XCTAssertTrue(state.isHidden(picture("unmarked", SignalStickerFile.picked, side: 256)), "from an older app")
        XCTAssertTrue(state.isHidden(picture("kept", StickerFileName.of(SignalStickerFile.release), side: 128)), "kept, then sent again")
        XCTAssertFalse(state.isHidden(picture("other", StickerFileName.of("ko_quan_tam.png"), side: 128)), "another sticker")
        XCTAssertFalse(state.isHidden(picture("photo", "shot.png", side: 256)))
        XCTAssertTrue(ChatHiddenMessages(accountId: "a", defaults: d).all.isEmpty, "nothing is written for it")

        state.setHidden(flutter, false)
        XCTAssertFalse(state.isHidden(flutter))
        XCTAssertTrue(state.isHidden(mac))
        let again = ChatThreadState(accountId: "a", chat: Make.chat("g"))
        again.keepHiddenMessages(in: ChatHiddenMessages(accountId: "a", defaults: d))
        XCTAssertFalse(again.isHidden(flutter), "kept on this Mac")
        again.setHidden(flutter, true)
        XCTAssertTrue(again.isHidden(flutter))
        XCTAssertTrue(ChatHiddenMessages(accountId: "a", defaults: d).shown.isEmpty)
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
