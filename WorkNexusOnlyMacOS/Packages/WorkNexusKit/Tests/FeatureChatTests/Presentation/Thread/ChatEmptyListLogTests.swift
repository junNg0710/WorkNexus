import XCTest
@testable import FeatureChat

/// Not in the Flutter app: a chat on screen with messages and none showing says so to the log, and its list is built again.
@MainActor
final class ChatEmptyListLogTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    private func reading(rows: Int = 40, visible: Int = 0, onScreen: Bool = true, after: String = "back on screen",
                         around: Bool = false, offset: CGFloat = 815) -> ChatEmptyListLog.Reading {
        .init(chat: "29e308d9-d434-4211", after: after, rows: rows, visible: visible, onScreen: onScreen, stage: "all",
              loaded: true, around: around, metrics: ThreadScrollMetrics(offset: offset, content: 1638, container: 823), held: true,
              positioned: true, opened: true, scrolling: false)
    }

    private func log(_ lines: @escaping (String) -> Void) -> ChatEmptyListLog {
        ChatEmptyListLog(write: lines, window: { "app in front, window key, on screen" })
    }

    func testOnlyAListOnScreenWithMessagesAndNoneShowingIsBlank() {
        XCTAssertTrue(ChatEmptyListLog.isBlank(reading()))
        XCTAssertFalse(ChatEmptyListLog.isBlank(reading(visible: 3)))
        XCTAssertFalse(ChatEmptyListLog.isBlank(reading(rows: 0)), "a chat with no message has nothing to show")
        XCTAssertFalse(ChatEmptyListLog.isBlank(reading(onScreen: false)), "a chat kept behind another shows nothing by design")
    }

    func testOnlyAListThatCannotBeShowingAnythingElseIsBuiltAgain() {
        XCTAssertTrue(ChatEmptyListLog.needsRebuild(reading()))
        XCTAssertTrue(ChatEmptyListLog.needsRebuild(reading(after: "opened")))
        XCTAssertTrue(ChatEmptyListLog.needsRebuild(reading(after: ChatEmptyListLog.rowsLeft)), "scrolled to its end, the end mark shows")
        XCTAssertFalse(ChatEmptyListLog.needsRebuild(reading(after: ChatEmptyListLog.rowsLeft, offset: 200)),
                       "scrolled into the middle of a message taller than the screen")
        XCTAssertFalse(ChatEmptyListLog.needsRebuild(reading(around: true)), "built again, a jumped-to message would lose its place")
        XCTAssertFalse(ChatEmptyListLog.needsRebuild(reading(visible: 2)))
    }

    func testABlankListIsBuiltAgainAFewTimesThenOnlyNotedOnceInAWhile() {
        var lines: [String] = []
        let log = log { lines.append($0) }
        XCTAssertFalse(log.note(reading(visible: 2), build: 0, now: start))
        XCTAssertEqual(lines, [])

        for build in 0..<ChatEmptyListLog.rebuilds {
            XCTAssertTrue(log.note(reading(after: "opened"), build: build, now: start.addingTimeInterval(Double(build))))
            XCTAssertEqual(log.build, build + 1)
        }
        XCTAssertEqual(lines.count, 3)
        XCTAssertEqual(lines[0], "No message on screen in chat 29e308d9 a moment after opened: 40 rows, stage all, "
            + "list 823 pt high holding 1638 pt; loaded, not around a message, at its end, not near its top, not away from the newest, "
            + "held at the end, placed, opened, not scrolling; app in front, window key, on screen; building the list again (1 of 3)")

        XCTAssertFalse(log.note(reading(), build: 3, now: start.addingTimeInterval(5)), "not built again more than that")
        XCTAssertEqual(lines.count, 3, "and not noted again within the gap")
        XCTAssertFalse(log.note(reading(), build: 3, now: start.addingTimeInterval(ChatEmptyListLog.gap + 5)))
        XCTAssertEqual(lines.count, 4)
        XCTAssertTrue(lines[3].hasSuffix("; built again 3 times already, left as it is"))
    }

    func testAListBuiltAgainThatShowsItsMessagesSaysSo() {
        var lines: [String] = []
        let log = log { lines.append($0) }
        XCTAssertTrue(log.note(reading(), build: 0, now: start))
        XCTAssertFalse(log.note(reading(), build: 0, now: start.addingTimeInterval(1)), "a reading from the list replaced is not taken")
        XCTAssertFalse(log.note(reading(onScreen: false), build: 1, now: start.addingTimeInterval(1)))
        XCTAssertFalse(log.note(reading(visible: 12), build: 1, now: start.addingTimeInterval(2)))
        XCTAssertEqual(lines.count, 2)
        XCTAssertEqual(lines[1], "Chat 29e308d9 shows its messages again after its list was built again: 12 of 40 rows on screen")
        XCTAssertFalse(log.note(reading(visible: 9), build: 1, now: start.addingTimeInterval(3)))
        XCTAssertEqual(lines.count, 2, "said once")
    }

    func testAListOnlyScrolledIntoATallMessageIsNotedNotBuiltAgain() {
        var lines: [String] = []
        let log = log { lines.append($0) }
        XCTAssertFalse(log.note(reading(after: ChatEmptyListLog.rowsLeft, offset: 200), build: 0, now: start))
        XCTAssertEqual(log.build, 0)
        XCTAssertEqual(lines.count, 1)
        XCTAssertFalse(lines[0].contains("building"))
    }
}
