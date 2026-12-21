import XCTest
@testable import FeatureChat

/// A sideways drag of the fitted picture in the viewer goes to the next or previous one.
final class ChatImageSwipeTests: XCTestCase {
    private func decide(_ dx: CGFloat, _ velocity: CGFloat = 0, previous: Bool = true, next: Bool = true) -> ChatImageSwipe {
        ChatImageSwipe.decide(dx: dx, velocity: velocity, width: 1000, hasPrevious: previous, hasNext: next)
    }

    func testPastAFifthOfTheWidthItGoesOnElseItStays() {
        XCTAssertEqual(decide(-250), .next, "leftwards: the next one")
        XCTAssertEqual(decide(250), .previous)
        XCTAssertEqual(decide(-150), .stay)
        XCTAssertEqual(decide(-250, next: false), .stay, "nothing after the last")
        XCTAssertEqual(decide(250, previous: false), .stay)
    }

    func testAFlingGoesHoweverShortAndOneThrownBackIsUndone() {
        XCTAssertEqual(decide(-30, -900), .next)
        XCTAssertEqual(decide(30, 900), .previous)
        XCTAssertEqual(decide(-300, 900), .stay, "thrown back against the drag")
    }

    func testPastTheFirstOrLastThePictureOnlyGivesALittle() {
        XCTAssertEqual(ChatImageSwipe.offset(-200, hasPrevious: true, hasNext: true), -200)
        XCTAssertEqual(ChatImageSwipe.offset(-200, hasPrevious: true, hasNext: false), -50)
        XCTAssertEqual(ChatImageSwipe.offset(200, hasPrevious: false, hasNext: true), 50)
    }
}
