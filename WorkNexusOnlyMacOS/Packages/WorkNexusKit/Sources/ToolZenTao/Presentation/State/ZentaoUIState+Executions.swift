/// Not in the Flutter app, which asked ZenTao for the executions of every project each time the Tasks board opened:
/// an account of 27 projects sent 27 requests, one after the other, before the board's own.
import CoreDomain
import Foundation

/// Where a project's execution list stands with ZenTao this session. A list on screen before ZenTao answered is the
/// one kept on disk.
enum ZentaoExecutionRead { case reading, read, failed }

extension ZentaoUIState {
    static func executionsKey(_ accountId: String, _ projectId: String) -> String { "\(accountId):\(projectId)" }

    public func executionsOf(accountId: String, projectId: String) -> ZentaoLoad<[ProviderExecution]>? {
        executions[Self.executionsKey(accountId, projectId)]
    }

    /// The executions the account's projects are known to have, in project order.
    func knownExecutions(accountId: String) -> [ProviderExecution] {
        (projects[accountId]?.value ?? []).flatMap { executionsOf(accountId: accountId, projectId: $0.id)?.value ?? [] }
    }

    /// The executions of one project. A list kept on disk stays on screen until ZenTao answers, and ZenTao is asked
    /// once a session: `force` asks again, and so does a read that failed - unless `retry` is false, for a caller that
    /// runs again when a read ends and would otherwise ask without end.
    public func loadExecutions(accountId: String, projectId: String, force: Bool = false, retry: Bool = true) {
        let key = Self.executionsKey(accountId, projectId)
        switch executionReads[key] {
        case .reading?: return
        case .read? where !force: return
        case .failed? where !force && !retry: return
        default: break
        }
        executionReads[key] = .reading
        if executions[key]?.value == nil { executions[key] = .loading }
        Task {
            switch await deps.tickets.listProjectExecutions(accountId: accountId, projectId: projectId) {
            case .success(let list):
                if executions[key]?.value != list { executions[key] = .loaded(list) }
                executionReads[key] = .read
                confirmOpenExecution(accountId: accountId, projectId: projectId, list: list)
            case .failure(let f):
                if executions[key]?.value == nil { executions[key] = .failed(f) }
                executionReads[key] = .failed
            }
        }
    }

    /// Shows the execution lists kept on disk, once an account: a pinned or first execution is then named, and the
    /// board opened on it, before ZenTao has listed anything.
    func loadStoredExecutions(_ accountId: String) {
        guard executionCaches[accountId] == nil else { return }
        executionCaches[accountId] = false
        Task {
            for (projectId, list) in await deps.tickets.cachedProjectExecutions(accountId: accountId) {
                let key = Self.executionsKey(accountId, projectId)
                // ZenTao's own answer stands when it came first.
                if executions[key]?.value == nil { executions[key] = .loaded(list) }
            }
            executionCaches[accountId] = true
        }
    }

    /// Whether the lists on disk are on screen. Nothing is picked or asked for before: every project would be asked.
    func storedExecutionsShown(_ accountId: String) -> Bool { executionCaches[accountId] == true }

    /// Reads what names the account's pinned executions: from ZenTao, the projects the pins are in (one may have been
    /// renamed or closed since its list was kept), and every project that has no list while a pin is in none.
    func loadPinnedExecutions(accountId: String) {
        let pins = Set(ZentaoNavLogic.pinnedExecutionIds(taskBoard.settings.pinnedExecutions, accountId: accountId))
        guard !pins.isEmpty else { return }
        loadProjects(accountId)
        loadStoredExecutions(accountId)
        guard storedExecutionsShown(accountId), let projects = projects[accountId]?.value else { return }
        var found = Set<String>(), unlisted: [String] = []
        for p in projects {
            guard let list = executionsOf(accountId: accountId, projectId: p.id)?.value else { unlisted.append(p.id); continue }
            let here = list.map(\.id).filter(pins.contains)
            guard !here.isEmpty else { continue }
            found.formUnion(here)
            loadExecutions(accountId: accountId, projectId: p.id, retry: false)
        }
        if found != pins { for id in unlisted { loadExecutions(accountId: accountId, projectId: id, retry: false) } }
    }

    /// Whether every project of the account has answered for its executions - with a list, or (`failures`) by
    /// failing - and none is being read. Only then is a pin that no list names known to be in none of them.
    func executionListsSettled(accountId: String, failures: Bool = false) -> Bool {
        guard storedExecutionsShown(accountId), let projects = projects[accountId]?.value else { return false }
        return projects.allSatisfy { p in
            let key = Self.executionsKey(accountId, p.id)
            guard executionReads[key] != .reading, let list = executions[key] else { return false }
            return list.value != nil || (failures && list.failure != nil)
        }
    }

    /// What `keepTaskBoardScope` waits on, as a value that changes when any of it arrives: the projects, the lists
    /// on disk, an execution list, the end of a read.
    func executionsSignature(accountId: String) -> [String] {
        guard let projects = projects[accountId]?.value else { return [] }
        return ["\(storedExecutionsShown(accountId))"] + projects.map { p in
            let key = Self.executionsKey(accountId, p.id)
            return "\(p.id):\(executions[key]?.value?.count ?? -1):\(executionReads[key].map { "\($0)" } ?? "")"
        }
    }

    /// A project's list as ZenTao has it now. The open execution takes the name it has there; and a board that
    /// opened by itself on an execution only a list on disk named leaves it when ZenTao no longer lists it, so
    /// `keepTaskBoardScope` picks again.
    private func confirmOpenExecution(accountId: String, projectId: String, list: [ProviderExecution]) {
        guard let open = execution, open.accountId == accountId, open.projectId == projectId else { return }
        let unconfirmed = unconfirmedExecution == ZentaoNavLogic.executionKey(accountId: accountId, executionId: open.executionId)
        if unconfirmed { unconfirmedExecution = nil }
        if let now = list.first(where: { $0.id == open.executionId }) {
            if now.name != open.executionName { execution?.executionName = now.name }
        } else if unconfirmed {
            clearExecution()
        }
    }
}
