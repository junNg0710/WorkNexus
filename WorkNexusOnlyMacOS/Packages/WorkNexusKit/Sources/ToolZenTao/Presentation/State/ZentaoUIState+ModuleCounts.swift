/// Not in the Flutter app: the module tree's counts come from ZenTao, so every module shows how many tasks it holds as
/// soon as the execution opens, not only once its tasks have been loaded by picking it.
import CoreDomain
import Foundation
import SharedKit

extension ZentaoUIState {
    enum ModuleCountsReload {
        /// Another execution: what was counted is dropped at once.
        case newExecution
        /// The board's own refresh: the counts on screen stay until new ones arrive, at most every `moduleCountsEvery`.
        case refresh
        /// Asked for (the tree's reload button, after tasks were changed in bulk).
        case now
    }

    /// One counting of the open execution: the columns asked for so far (counted, being counted, waiting or failed),
    /// so a column is asked once, those still waiting their turn, and the signal that stops its requests when another
    /// counting replaces it.
    struct ModuleCountsRun {
        var generation = 0
        var at = Date.distantPast
        var asked: Set<ZenTaoTaskColumn> = []
        var waiting: [ZenTaoTaskColumn] = []
        var counting = false
        var cancel = CancelSignal()
    }

    /// The least time between two counts made for the board's periodic refresh.
    static let moduleCountsEvery: TimeInterval = 300

    /// Counts the open execution's tasks by module again.
    func reloadTaskModuleCounts(_ why: ModuleCountsReload) {
        if why == .newExecution { taskModuleCounts = [:] }
        if why == .refresh, Date().timeIntervalSince(taskModuleCountsRun.at) < Self.moduleCountsEvery { return }
        taskModuleCountsRun.cancel.cancel()
        taskModuleCountsRun = ModuleCountsRun(generation: taskModuleCountsRun.generation + 1, at: Date())
        // An execution being opened has not set its board's filter yet: its columns are known a turn later.
        if why == .newExecution { Task { @MainActor [weak self] in self?.countShownTaskColumns() } } else { countShownTaskColumns() }
    }

    /// Counts the columns on screen this counting has not asked for yet: a column not shown costs nothing until its
    /// status is put on screen. A column that cannot be counted keeps what it had.
    ///
    /// One column at a time, also when more are put on screen meanwhile: ZenTao keeps the status being counted in the
    /// session, so two counts taking turns each had to set it again before every request, and took twice as long.
    func countShownTaskColumns() {
        guard let execution, taskTeam == nil else { return }
        let columns = shownTaskColumns.filter { !taskModuleCountsRun.asked.contains($0) }
        guard !columns.isEmpty else { return }
        taskModuleCountsRun.asked.formUnion(columns)
        taskModuleCountsRun.waiting.append(contentsOf: columns)
        guard !taskModuleCountsRun.counting else { return }
        taskModuleCountsRun.counting = true
        let generation = taskModuleCountsRun.generation, cancel = taskModuleCountsRun.cancel, pages = deps.viewPages
        Task { [weak self] in
            let modules = await self?.taskModuleLinks(execution)
            while let self, self.taskModuleCountsRun.generation == generation {
                guard let modules, !self.taskModuleCountsRun.waiting.isEmpty else {
                    self.taskModuleCountsRun.counting = false
                    return
                }
                let column = self.taskModuleCountsRun.waiting.removeFirst()
                let counted = await pages.countExecutionTasksByModule(accountId: execution.accountId, executionId: execution.executionId,
                                                                      browseType: column.browseType, modules: modules, cancel: cancel)
                guard self.taskModuleCountsRun.generation == generation else { return }
                if let counts = counted.value, self.taskModuleCounts[column] != counts { self.taskModuleCounts[column] = counts }
            }
        }
    }

    /// The execution's module tree: the list on screen, or read for the count when the tree has not loaded it yet.
    private func taskModuleLinks(_ execution: ZentaoExecutionSelection) async -> [ZenTaoModuleLink]? {
        var paths = moduleNames["t:\(execution.accountId):\(execution.executionId)"]?.value
        if paths == nil {
            let read = await deps.editor.taskOptions(accountId: execution.accountId, executionId: execution.executionId)
            paths = read.value?.modules.map { ZentaoModulePath(id: $0.value, path: Self.stripLeadingSlash($0.label)) }
        }
        return paths.map { list in LinkZenTaoModules()(paths: list.map { (id: $0.id, path: $0.path) }) }
    }

    /// The columns the Tasks board shows: those its status filter names, or all of them.
    var shownTaskColumns: [ZenTaoTaskColumn] {
        let named = taskBoard.filter.zentaoStatuses
        return named.isEmpty ? ZenTaoTaskColumn.allCases : ZenTaoTaskColumn.allCases.filter { named.contains($0.name) }
    }

    /// How many tickets each module holds in the columns the board shows, as ZenTao counts them (module id -> tickets,
    /// `"0"`: no module). Nil when the tree has to count the loaded tickets itself: a bug board or a team's board,
    /// a filter besides status and module (ZenTao counted every assignee, priority and keyword), or a column on
    /// screen not counted yet.
    func moduleCountsFromServer(bugs: Bool) -> [String: Int]? {
        guard !bugs, taskTeam == nil, execution != nil, !leader(bugs: false).isActive else { return nil }
        var rest = taskBoard.filter
        rest.modules = []
        rest.zentaoStatuses = []
        guard !rest.narrowsTickets else { return nil }
        var out: [String: Int] = [:]
        for column in shownTaskColumns {
            guard let counts = taskModuleCounts[column] else { return nil }
            for (id, n) in counts { out[id, default: 0] += n }
        }
        return out
    }
}
