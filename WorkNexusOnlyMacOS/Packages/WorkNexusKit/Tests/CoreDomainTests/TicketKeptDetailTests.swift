import CoreDomain
import XCTest

/// Not in the Flutter app: what a list does not tell about a task stays as the task's own page wrote it.
final class TicketKeptDetailTests: XCTestCase {
    private func task(_ entity: ZenTaoTaskEntity) -> Ticket {
        Ticket(id: "zt:task:1", accountId: "zt", projectId: "zt:Task", providerType: .zentao, externalKey: "1", title: "Parent", body: "",
               priority: .medium, status: .todo, providerStatus: "wait", sourceHash: "h", providerEntity: .zentaoTask(entity))
    }

    private func entity(_ ticket: Ticket) -> ZenTaoTaskEntity {
        if case .zentaoTask(let e)? = ticket.providerEntity { return e }
        XCTFail("not a task"); return ZenTaoTaskEntity()
    }

    private let page = ZenTaoTaskEntity(
        subtasks: [TicketSubtask(id: "2", title: "Flow 1", status: .todo, priority: 3, assignee: "Sang Chau"),
                   TicketSubtask(id: "3", title: "Step", status: .todo, assignee: "Sang Chau", parentId: "2")],
        execution: "9", isParent: true, openedByHandle: "JunNg", executionName: "VN_Wallet", openedBy: "JunNg-VN-Flutter")

    func testAListThatNamesNoSubtasksLeavesTheOnesTheTasksPageListed() {
        let listed = task(ZenTaoTaskEntity(execution: "9", openedByHandle: "JunNg", openedBy: "JunNg"))
        let merged = entity(listed.keepingDetail(of: task(page)))
        XCTAssertEqual(merged.subtasks, page.subtasks)
        XCTAssertTrue(merged.isParent)
        XCTAssertEqual(merged.executionName, "VN_Wallet")
        XCTAssertEqual(merged.openedBy, "JunNg-VN-Flutter", "the login a list gives does not replace the name")
    }

    func testASubtaskTheListNamesTakesItsStatusAndANewOneIsAdded() {
        let listed = task(ZenTaoTaskEntity(subtasks: [TicketSubtask(id: "2", title: "Flow 1 renamed", status: .done, assignee: "sangchau"),
                                                      TicketSubtask(id: "4", title: "New", status: .todo)], isParent: true))
        let subtasks = entity(listed.keepingDetail(of: task(page))).subtasks
        XCTAssertEqual(subtasks.map(\.id), ["2", "3", "4"])
        XCTAssertEqual(subtasks[0].status, .done)
        XCTAssertEqual(subtasks[0].title, "Flow 1 renamed")
        XCTAssertEqual(subtasks[0].priority, 3)
        XCTAssertEqual(subtasks[0].assignee, "Sang Chau", "the page's name stays over the list's login")
        XCTAssertEqual(subtasks[1].parentId, "2")
    }

    func testANameIsNotKeptForAnotherExecutionOrOpener() {
        let listed = task(ZenTaoTaskEntity(execution: "12", openedByHandle: "cat", openedBy: "cat"))
        let merged = entity(listed.keepingDetail(of: task(page)))
        XCTAssertNil(merged.executionName)
        XCTAssertEqual(merged.openedBy, "cat")
    }

    private func bug(_ body: String, _ files: [TicketAttachment]) -> Ticket {
        Ticket(id: "zt:bug:7", accountId: "zt", projectId: "zt:Bug", providerType: .zentao, externalKey: "7", title: "Bug", body: body,
               priority: .medium, status: .todo, providerStatus: "active", sourceHash: body,
               providerEntity: .zentaoBug(ZenTaoBugEntity(attachments: files)))
    }

    private let file = TicketAttachment(id: "35556", title: "shot.png", url: "https://z/file-download-35556.png")

    func testABugKeepsTheFilesItsPageListedAndItsStepsAsThePageWroteThem() {
        let page = bug(#"<p><img onload="setImageSize(this,0)" src="https://z/file-read-1.png" alt="a" /></p>"#, [file])
        let listed = bug(#"<p><img src="https://z/file-read-1.png" alt="a" /></p>"#, [])
        let merged = listed.keepingDetail(of: page)
        XCTAssertEqual(merged, page, "nothing new: the row is left as it is")
    }

    func testABugsNewStepsAndFilesFromTheListWin() {
        let page = bug("<p>old</p>", [file])
        let other = TicketAttachment(id: "9", title: "log.txt", url: "https://z/file-download-9.txt")
        let merged = bug("<p>new</p>", [other]).keepingDetail(of: page)
        XCTAssertEqual(merged.body, "<p>new</p>")
        XCTAssertEqual(merged.sourceHash, "<p>new</p>")
        if case .zentaoBug(let e)? = merged.providerEntity { XCTAssertEqual(e.attachments, [other]) } else { XCTFail("not a bug") }
        XCTAssertEqual(bug("<p>new</p>", []).keepingDetail(of: page).body, "<p>new</p>")
    }

    func testWithNothingStoredOrAnotherKindTheListedTicketIsWritten() {
        let listed = task(ZenTaoTaskEntity(execution: "9"))
        XCTAssertEqual(listed.keepingDetail(of: nil), listed)
        var bug = task(page); bug.providerEntity = .zentaoBug(ZenTaoBugEntity())
        XCTAssertEqual(listed.keepingDetail(of: bug), listed)
        XCTAssertEqual(bug.keepingDetail(of: task(page)), bug)
    }
}
