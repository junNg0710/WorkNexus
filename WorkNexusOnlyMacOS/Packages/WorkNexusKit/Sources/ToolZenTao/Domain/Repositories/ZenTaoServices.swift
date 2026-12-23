import CoreDomain
import Foundation

/// Ported from: lib/tools/zentao/domain/repositories/zentao_view_pages.dart
/// Pages of a ZenTao server-side ticket view, stored locally as they arrive.
public protocol ZenTaoViewPages: Sendable {
    func syncProductBugsPage(accountId: String, productId: String, browseType: String, page: Int, limit: Int,
                             sort: TicketSort, cancel: CancelSignal?) async -> Outcome<ViewPage>
    func syncExecutionTasksPage(accountId: String, executionId: String, browseType: String, page: Int, limit: Int,
                                sort: TicketSort, cancel: CancelSignal?) async -> Outcome<ViewPage>
    /// The same views narrowed on the server to module `module` and the modules inside it (nil: every module), so a
    /// module's tickets come without reading the whole product or execution. Not in the Flutter app.
    func syncProductBugsPage(accountId: String, productId: String, browseType: String, module: String?, page: Int, limit: Int,
                             sort: TicketSort, cancel: CancelSignal?) async -> Outcome<ViewPage>
    func syncExecutionTasksPage(accountId: String, executionId: String, browseType: String, module: String?, page: Int, limit: Int,
                                sort: TicketSort, cancel: CancelSignal?) async -> Outcome<ViewPage>
    /// How many tasks each module of an execution holds in task view `browseType` (module id -> tasks; `"0"`: no
    /// module), counted by ZenTao, so the module tree need not load the tasks to count them. `modules`: the execution's
    /// module tree, for a ZenTao that has to be asked module by module. Not in the Flutter app.
    func countExecutionTasksByModule(accountId: String, executionId: String, browseType: String, modules: [ZenTaoModuleLink],
                                     cancel: CancelSignal?) async -> Outcome<[String: Int]>
    /// Everything assigned to `login` across every execution (tasks) or product (bugs), read page after page up to `cap`
    /// tickets and stored locally. Not in the Flutter app (a team leader's view of a person).
    func syncAssignedWork(accountId: String, login: String, bugs: Bool, cap: Int, cancel: CancelSignal?) async -> Outcome<ZenTaoPersonWork>
}

public extension ZenTaoViewPages {
    /// A source that cannot count: the tree counts what is loaded.
    func countExecutionTasksByModule(accountId: String, executionId: String, browseType: String, modules: [ZenTaoModuleLink],
                                     cancel: CancelSignal?) async -> Outcome<[String: Int]> {
        .failure(.validation("This source does not count tasks by module"))
    }
    /// A source that cannot narrow by module answers the whole view: the board still filters what it shows.
    func syncProductBugsPage(accountId: String, productId: String, browseType: String, module: String?, page: Int, limit: Int,
                             sort: TicketSort, cancel: CancelSignal?) async -> Outcome<ViewPage> {
        await syncProductBugsPage(accountId: accountId, productId: productId, browseType: browseType, page: page, limit: limit, sort: sort, cancel: cancel)
    }
    func syncExecutionTasksPage(accountId: String, executionId: String, browseType: String, module: String?, page: Int, limit: Int,
                                sort: TicketSort, cancel: CancelSignal?) async -> Outcome<ViewPage> {
        await syncExecutionTasksPage(accountId: accountId, executionId: executionId, browseType: browseType, page: page, limit: limit, sort: sort, cancel: cancel)
    }
    func syncAssignedWork(accountId: String, login: String, bugs: Bool, cap: Int, cancel: CancelSignal?) async -> Outcome<ZenTaoPersonWork> {
        .failure(.unexpected("Reading a person's work is not available"))
    }
}

/// Ported from: lib/tools/zentao/domain/repositories/zentao_task_bugs.dart
/// Brings a ZenTao task's related bugs into the local database.
public protocol ZenTaoTaskBugs: Sendable {
    func syncTaskBugs(accountId: String, executionId: String, taskId: String) async -> Outcome<Void>
}
