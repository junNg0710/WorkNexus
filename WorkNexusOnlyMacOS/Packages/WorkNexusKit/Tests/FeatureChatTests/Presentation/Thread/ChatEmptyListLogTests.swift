import XCTest
@testable import FeatureChat

/// Not in the Flutter app: a chat on screen with messages and none showing says so to the log.
@MainActor
final class ChatEmptyListLogTests: XCTestCase {
    private func reading(rows: Int = 40, visible: Int = 0, onScreen: Bool = true) -> ChatEmptyListLog.Reading {
        .init(chat: "29e308d9-d434-4211", after: "back on screen", rows: rows, visible: visible, onScreen: onScreen, stage: "all",
              loaded: true, around: false, metrics: ThreadScrollMetrics(offset: 815, content: 1638, container: 823), held: true,
              positioned: true, opened: true, scrolling: false)
    }

    func testOnlyAListOnScreenWithMessagesAndNoneShowingIsBlank() {
        XCTAssertTrue(ChatEmptyListLog.isBlank(reading()))
        XCTAssertFalse(ChatEmptyListLog.isBlank(reading(visible: 3)))
        XCTAssertFalse(ChatEmptyListLog.isBlank(reading(rows: 0)), "a chat with no message has nothing to show")
        XCTAssertFalse(ChatEmptyListLog.isBlank(reading(onScreen: false)), "a chat kept behind another shows nothing by design")
    }

    func testABlankListIsNotedOnceInAWhileWithWhatItKnows() {
        var lines: [String] = []
        let log = ChatEmptyListLog(write: { lines.append($0) }, window: { "app in front, window key, on screen" })
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        log.note(reading(visible: 2), now: start)
        XCTAssertEqual(lines, [])
        log.note(reading(), now: start)
        log.note(reading(), now: start.addingTimeInterval(5))
        XCTAssertEqual(lines.count, 1, "not again within the gap")
        log.note(reading(), now: start.addingTimeInterval(ChatEmptyListLog.gap + 1))
        XCTAssertEqual(lines.count, 2)
        XCTAssertEqual(lines[0], "No message on screen in chat 29e308d9 a moment after back on screen: 40 rows, stage all, "
            + "list 823 pt high holding 1638 pt; loaded, not around a message, at its end, not near its top, not away from the newest, "
            + "held at the end, placed, opened, not scrolling; app in front, window key, on screen")
    }
}
