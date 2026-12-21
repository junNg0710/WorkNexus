import XCTest
@testable import FeatureChat

final class ListChatWorkTests: XCTestCase {
    private func urls(_ m: ChatMessage) -> [String] {
        if case .text(let t, _) = m.content { return t.split(separator: " ").map(String.init).filter { $0.contains("://") } }
        return []
    }

    func testTheWorkAChatLinksComesOnceEachTheOneMentionedLastFirst() {
        let bug = "https://zentao.example.com/index.php?m=bug&f=view&bugID=12"
        let bugAgain = "https://zentao.example.com/bug-view-12.html"
        let task = "https://zentao.example.com/task-view-7.html"
        let story = "https://zentao.example.com/story-view-3.html"
        let mr = "https://gitlab.example.com/team/app/-/merge_requests/40"
        let issue = "https://gitlab.example.com/team/app/-/issues/41"
        // Newest first, as the chat's link messages are read.
        let messages = [
            Make.message("3", at: Make.t0.addingTimeInterval(30), content: .text("again \(bugAgain) and \(story)"), serverId: 3),
            Make.message("2", at: Make.t0.addingTimeInterval(20), content: .text("\(mr) \(issue)"), serverId: 2),
            Make.message("x", at: Make.t0.addingTimeInterval(15), content: .text("gone \(task)"), serverId: 9, deleted: true),
            Make.message("1", at: Make.t0, content: .text("see \(bug) \(task)"), serverId: 1),
        ]
        let work = ListChatWork()(messages, urls: urls)
        XCTAssertEqual(work.map(\.url), [bugAgain, mr, task])
        XCTAssertEqual(work.map(\.kind), [.bug, .mergeRequest, .task])
        XCTAssertEqual(work.map(\.messageServerId), [3, 2, 1])
        XCTAssertEqual(work.first?.at, Make.t0.addingTimeInterval(30))
    }
}
