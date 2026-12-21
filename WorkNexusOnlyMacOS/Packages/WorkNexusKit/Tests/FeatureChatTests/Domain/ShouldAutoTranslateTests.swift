import CoreDomain
import XCTest
@testable import FeatureChat

/// Which messages a chat set to translate what it shows translates on its own.
final class ShouldAutoTranslateTests: XCTestCase {
    private let vi = ChatAutoTranslate(lang: "vi")
    /// Reads every text as `code`.
    private func wants(reading code: String?) -> ShouldAutoTranslate { ShouldAutoTranslate(language: { _ in code }) }

    func testOnlySomeoneElsesTextUnlessTheRuleTakesTheUsersOwn() {
        let wants = wants(reading: "en")
        XCTAssertTrue(wants(Make.message(content: .text("see you tomorrow")), rule: vi))
        let mine = Make.message(content: .text("see you tomorrow"), mine: true)
        XCTAssertFalse(wants(mine, rule: vi), "the user's own messages are left alone unless asked for")
        XCTAssertTrue(wants(mine, rule: ChatAutoTranslate(lang: "vi", own: true)))
        var gone = Make.message(content: .text("see you tomorrow")); gone.deleted = true
        XCTAssertFalse(wants(gone, rule: vi))
        XCTAssertFalse(wants(Make.message(content: .image(ImageContent(fileId: 1, name: "a.png", size: 1, time: 1))), rule: vi))
    }

    func testOnlyMessagesSentSinceItWasTurnedOnUnlessTheRuleTakesEarlierOnes() throws {
        let wants = wants(reading: "en"), on = Date(timeIntervalSince1970: 1_000_000)
        let before = Make.message(at: on.addingTimeInterval(-60), content: .text("see you tomorrow"))
        let after = Make.message(at: on.addingTimeInterval(60), content: .text("see you tomorrow"))
        let fromNow = ChatAutoTranslate(lang: "vi", since: on)
        XCTAssertFalse(wants(before, rule: fromNow), "what was sent before it was turned on is left alone")
        XCTAssertTrue(wants(after, rule: fromNow))
        XCTAssertTrue(wants(before, rule: ChatAutoTranslate(lang: "vi", since: on, old: true)))
        // Kept and read back: a rule saved before these fields existed has no limit.
        let saved = try JSONDecoder().decode(ChatAutoTranslate.self, from: JSONEncoder().encode(fromNow))
        XCTAssertEqual(saved, fromNow)
        let older = try JSONDecoder().decode(ChatAutoTranslate.self, from: Data(#"{"lang": "vi", "own": true}"#.utf8))
        XCTAssertEqual(older, ChatAutoTranslate(lang: "vi", own: true))
    }

    func testATextInTheChatsLanguageAlreadyIsLeftAlone() {
        XCTAssertFalse(wants(reading: "vi")(Make.message(content: .text("hẹn gặp lại ngày mai")), rule: vi))
        XCTAssertFalse(wants(reading: "zh-Hans")(Make.message(content: .text("明天见")), rule: ChatAutoTranslate(lang: "zh")))
        XCTAssertTrue(wants(reading: "zh-Hans")(Make.message(content: .text("明天见")), rule: vi))
        XCTAssertTrue(wants(reading: nil)(Make.message(content: .text("mai gap nhe")), rule: vi), "a language that cannot be told is translated")
    }

    func testATextWithNothingToReadIsLeftAlone() {
        let wants = wants(reading: "en")
        for text in ["ok", "👍👍", "12:30", "https://example.com/a/b?c=d", "[@Lan](@#12) [@Minh](@#13)", "`let x = 1`", "@all"] {
            XCTAssertFalse(wants(Make.message(content: .text(text)), rule: vi), text)
        }
        XCTAssertTrue(wants(Make.message(content: .text("[@Lan](@#12) please check https://example.com")), rule: vi))
        XCTAssertTrue(self.wants(reading: "zh-Hans")(Make.message(content: .text("好的")), rule: vi), "two Chinese letters are words")
    }

    func testATranslationThatSaysTheSameAddsNothing() {
        XCTAssertFalse(ShouldAutoTranslate.adds("OK, thanks!", to: "ok thanks"))
        XCTAssertFalse(ShouldAutoTranslate.adds("@Lan xong rồi", to: "[@Lan](@#12) xong rồi"))
        XCTAssertTrue(ShouldAutoTranslate.adds("Hẹn gặp lại", to: "See you"))
    }
}
