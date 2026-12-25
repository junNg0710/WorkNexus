import CoreDomain
import Foundation

/// Server-side ticket views, written to the local ticket store as they arrive. Ported from
/// zentao_ticket_service_impl.dart.
extension ZenTaoTicketServiceImpl {
    public func syncProductBugsPage(accountId: String, productId: String, browseType: String, page: Int, limit: Int,
                                    sort: TicketSort, cancel: CancelSignal?) async -> Outcome<ViewPage> {
        await syncProductBugsPage(accountId: accountId, productId: productId, browseType: browseType, module: nil, page: page, limit: limit,
                                  sort: sort, cancel: cancel)
    }

    public func syncProductBugsPage(accountId: String, productId: String, browseType: String, module: String?, page: Int, limit: Int,
                                    sort: TicketSort, cancel: CancelSignal?) async -> Outcome<ViewPage> {
        guard await accounts.account(id: accountId) != nil else { return .failure(.auth("ZenTao account not found")) }
        guard let adapter = await adapters.adapter(accountId: accountId) else { return .failure(.auth("No stored credentials for this account")) }
        let read = await PerformanceLog.measure("zentao: read bugs \(browseType) page \(page)", slowerThan: Self.slowRead) {
            if let module, let zentao = adapter as? ZenTaoProviderAdapter {
                return await zentao.listProductBugsPage(productId: productId, browseType: browseType, module: module, page: page, limit: limit,
                                                        sort: sort, cancel: cancel)
            }
            return await adapter.listProductBugsPage(productId: productId, browseType: browseType, page: page, limit: limit, sort: sort, cancel: cancel)
        }
        return await store(read)
    }

    public func countExecutionTasksByModule(accountId: String, executionId: String, browseType: String, modules: [ZenTaoModuleLink],
                                            cancel: CancelSignal?) async -> Outcome<[String: Int]> {
        guard let adapter = await adapters.adapter(accountId: accountId) as? ZenTaoProviderAdapter else { return .failure(.auth("No stored credentials for this account")) }
        let counts = await PerformanceLog.measure("zentao: count \(browseType) tasks by module", slowerThan: Self.slowRead) {
            await adapter.countExecutionTasksByModule(executionId: executionId, browseType: browseType, modules: modules, cancel: cancel)
        }
        if case .failure(let f) = counts, !(cancel?.isCancelled ?? false) {
            PerformanceLog.note("zentao: could not count \(browseType) tasks by module: \(f.message)")
        }
        return counts
    }

    public func syncExecutionTasksPage(accountId: String, executionId: String, browseType: String, page: Int, limit: Int,
                                       sort: TicketSort, cancel: CancelSignal?) async -> Outcome<ViewPage> {
        await syncExecutionTasksPage(accountId: accountId, executionId: executionId, browseType: browseType, module: nil, page: page, limit: limit,
                                     sort: sort, cancel: cancel)
    }

    public func syncExecutionTasksPage(accountId: String, executionId: String, browseType: String, module: String?, page: Int, limit: Int,
                                       sort: TicketSort, cancel: CancelSignal?) async -> Outcome<ViewPage> {
        guard await accounts.account(id: accountId) != nil else { return .failure(.auth("ZenTao account not found")) }
        guard let adapter = await adapters.adapter(accountId: accountId) else { return .failure(.auth("No stored credentials for this account")) }
        let read = await PerformanceLog.measure("zentao: read tasks \(browseType) page \(page)", slowerThan: Self.slowRead) {
            if let module, let zentao = adapter as? ZenTaoProviderAdapter {
                return await zentao.listExecutionTasksPage(executionId: executionId, browseType: browseType, module: module, page: page, limit: limit,
                                                           sort: sort, cancel: cancel)
            }
            return await adapter.listExecutionTasksPage(executionId: executionId, browseType: browseType, page: page, limit: limit, sort: sort, cancel: cancel)
        }
        return await store(read)
    }

    public func syncAssignedWork(accountId: String, login: String, bugs: Bool, cap: Int, cancel: CancelSignal?) async -> Outcome<ZenTaoPersonWork> {
        guard await accounts.account(id: accountId) != nil else { return .failure(.auth("ZenTao account not found")) }
        guard let adapter = await adapters.adapter(accountId: accountId) as? ZenTaoProviderAdapter else {
            return .failure(.auth("No signed-in ZenTao account"))
        }
        let userId: String
        switch await adapter.userId(of: login) {
        case .failure(let f): return .failure(f)
        case .success(let id): userId = id
        }
        // How ZenTao writes the login ("JunNg" for a "junng" typed at sign-in): the tickets carry that one.
        let real = adapter.zenTaoLogin(of: login).flatMap { $0 == login ? nil : $0 }
        let limit = 100
        var ids: [String] = []
        var seen = Set<String>()
        var total = 0
        var page = 1
        while true {
            if cancel?.isCancelled == true { return .failure(.cancelled("Reading \(login)'s work was stopped")) }
            let read = await PerformanceLog.measure("zentao: read \(bugs ? "bugs" : "tasks") of a person, page \(page)", slowerThan: Self.slowRead) {
                await adapter.listAssignedWorkPage(userId: userId, bugs: bugs, page: page, limit: limit, cancel: cancel)
            }
            switch await store(read) {
            case .failure(let f): return .failure(f)
            case .success(let v):
                total = v.total
                var added = 0
                for t in v.tickets where seen.insert(t.id).inserted { ids.append(t.id); added += 1 }
                // A page past the end answers the first again, so the total ends the read, and so does a page with nothing new.
                if !v.hasMore || added == 0 { return .success(ZenTaoPersonWork(ids: ids, total: total, truncated: false, login: real)) }
                if ids.count >= cap { return .success(ZenTaoPersonWork(ids: Array(ids.prefix(cap)), total: total, truncated: true, login: real)) }
            }
            page += 1
        }
    }

    private func store(_ res: Outcome<ViewPage>) async -> Outcome<ViewPage> {
        // Its time is written by the store itself ("db: write N tickets").
        if case .success(let page) = res { _ = await tickets.upsertTickets(await keepingDetail(page.tickets)) }
        return res
    }

    /// A page's tickets with what only a ticket's own page tells kept from the stored rows (a task's subtasks and
    /// names, a bug's files): written as the list gives them, the one open in the detail panel lost them at the
    /// board's next read, until it was refreshed or opened again.
    private func keepingDetail(_ listed: [Ticket]) async -> [Ticket] {
        var out: [Ticket] = []
        for t in listed {
            let hasDetail: Bool
            switch t.providerEntity {
            case .zentaoTask?, .zentaoBug?: hasDetail = true
            default: hasDetail = false
            }
            guard hasDetail, case .success(let stored?) = await tickets.ticket(id: t.id) else { out.append(t); continue }
            out.append(t.keepingDetail(of: stored))
        }
        return out
    }

    /// A list page read from the server slower than this is written to the performance log.
    static var slowRead: TimeInterval { 1.5 }

    public func syncTaskBugs(accountId: String, executionId: String, taskId: String) async -> Outcome<Void> {
        guard let task = Int(taskId) else { return .success(()) }
        let key = "\(accountId):\(executionId)"
        if coverageLock.withLock({ taskBugsCoverage[key]?.covers(task, now: Date()) }) == true { return .success(()) }
        guard await accounts.account(id: accountId) != nil else { return .failure(.auth("ZenTao account not found")) }
        guard let adapter = await adapters.adapter(accountId: accountId) as? ZenTaoProviderAdapter else {
            return .failure(.auth("No signed-in ZenTao account"))
        }
        switch await adapter.listTaskBugs(executionId: executionId, taskId: task) {
        case .failure(let f): return .failure(f)
        case .success(let read):
            _ = await tickets.upsertTickets(await keepingDetail(read.bugs))
            coverageLock.withLock {
                taskBugsCoverage[key] = TaskBugsCoverage(at: Date(), complete: read.complete, above: read.above, tasks: [task])
            }
            return .success(())
        }
    }
}
