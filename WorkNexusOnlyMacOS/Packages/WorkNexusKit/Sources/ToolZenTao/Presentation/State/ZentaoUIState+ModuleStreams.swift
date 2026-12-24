/// Not in the Flutter app: one module picked on a board is read from ZenTao as that module's own views, instead of
/// paging through the whole product or execution to find its tickets.
import CoreDomain
import Foundation
import SharedKit

extension ZentaoUIState {
    /// The one module picked on a board, which ZenTao can narrow its views to. Nil for none or several (those are
    /// filtered from what is loaded, as before), on a team's board (read per person, not per view), and for "no
    /// module" (ZenTao reads module 0 as every module).
    func pickedModule(bugs: Bool) -> String? {
        guard team(bugs: bugs) == nil, bugs ? product != nil : execution != nil else { return nil }
        let picked = (bugs ? bugBoard : taskBoard).filter.modules
        guard picked.count == 1, let id = picked.first, !id.isEmpty, id.allSatisfy(\.isNumber), Int(id) != 0 else { return nil }
        return id
    }

    /// The views a board's columns page through now: the picked module's, else the whole product's / execution's.
    var bugStreamsInUse: PagedViewsController<ZenTaoBugStream> { bugModule == nil ? bugStreams : bugModuleStreams }
    var taskStreamsInUse: PagedViewsController<ZenTaoTaskColumn> { taskModule == nil ? taskStreams : taskModuleStreams }

    /// Has the module views follow the module picked on each board. What the views of the module picked before loaded
    /// is kept, so its tickets and its count in the tree stay.
    func syncModuleStreams() {
        for bugs in [true, false] where pickedModule(bugs: bugs) != (bugs ? bugModule : taskModule) {
            if bugs {
                for (view, state) in bugModuleStreams.views where state.started { bugModuleKept[view, default: []].formUnion(state.ids) }
            } else {
                for (view, state) in taskModuleStreams.views where state.started { taskModuleKept[view, default: []].formUnion(state.ids) }
            }
            reopenModuleStreams(bugs: bugs)
        }
    }

    /// Starts the module views over for the module picked now (none: they hold nothing).
    func reopenModuleStreams(bugs: Bool) {
        let module = pickedModule(bugs: bugs)
        if bugs {
            bugModule = module
            let opening = Self.openingBugStreams(related: bugRelated) + (bugTab == .all ? [.all] : [])
            bugModuleStreams.open(views: module == nil ? [] : ZenTaoBugStream.allCases, opening: module == nil ? [] : opening)
        } else {
            taskModule = module
            let views = module == nil ? [] : ZenTaoTaskColumn.allCases
            taskModuleStreams.open(views: views, opening: views)
        }
    }

    /// What the module views loaded, by view: the ones of the module picked now and of those picked before.
    func moduleLoaded<V: Hashable & Sendable>(bugs: Bool, kept: [V: Set<String>], views: [V: PagedViewState]) -> [V: Set<String>] {
        var out = kept
        for (view, state) in views where state.started { out[view, default: []].formUnion(state.ids) }
        return out
    }

    /// Whether the board's filter can hide tickets of the pages read: the picked module does not once ZenTao narrows
    /// the views to it. A module with modules inside still does: ZenTao answers those too, the board shows its own only.
    func filterHidesTickets(bugs: Bool) -> Bool {
        var filter = (bugs ? bugBoard : taskBoard).filter
        if let module = bugs ? bugModule : taskModule, !unnarrowedModuleViews.contains(bugs ? "bugs" : "tasks"),
           !modulesWithChildren(bugs: bugs).contains(module) { filter.modules = [] }
        return filter.narrowsTickets
    }

    /// One page of a module view (a bug view or a task view) for the module picked on its board now.
    func fetchModulePage(bugs: ZenTaoBugStream?, tasks: ZenTaoTaskColumn?, page: Int, limit: Int, cancel: CancelSignal) async -> Outcome<ViewPage> {
        let ofBugs = bugs != nil
        guard let module = ofBugs ? bugModule : taskModule else { return .failure(.cancelled("No module is picked")) }
        if let held = loadedModulePage(bugs: bugs, tasks: tasks, module: module) { return .success(held) }
        let read: Outcome<ViewPage>
        if let bugs { read = await fetchBugPage(bugs, module: module, page: page, limit: limit, cancel: cancel) }
        else if let tasks { read = await fetchTaskPage(tasks, module: module, page: page, limit: limit, cancel: cancel) }
        else { return .failure(.cancelled("No view")) }
        checkModulePage(read, module: module, bugs: ofBugs)
        return read
    }

    /// Module `id` and the modules inside it: what ZenTao answers for a view narrowed to it.
    func moduleFamily(_ id: String, bugs: Bool) -> Set<String> { moduleIndex(bugs: bugs).family(of: id) }

    /// A module view's page answered from what the board holds: once the same view of the whole product or execution
    /// is loaded to its end, the module's tickets are among them and ZenTao need not be asked (two requests a view,
    /// each about half a second on a slow server, one after another on its session). Nil while that view has more to
    /// load, failed, or names tickets the board has not received yet.
    func loadedModulePage(bugs: ZenTaoBugStream?, tasks: ZenTaoTaskColumn?, module: String) -> ViewPage? {
        let ofBugs = bugs != nil
        var whole: PagedViewState?
        if let bugs { whole = bugStreams.views[bugs] } else if let tasks { whole = taskStreams.views[tasks] }
        guard let whole, whole.started, !whole.hasMore, !whole.loading, whole.failure == nil,
              boardModuleNames(bugs: ofBugs).value != nil else { return nil }
        let held = (ofBugs ? bugBoard : taskBoard).tickets.filter { whole.ids.contains($0.id) }
        guard held.count >= whole.ids.count else { return nil }
        let family = moduleFamily(module, bugs: ofBugs)
        let own = held.filter { family.contains(zentaoModuleOf($0) ?? "") }
        return ViewPage(tickets: own, total: own.count, hasMore: false)
    }

    /// Looks at a page read for `module`: tickets of modules outside it mean the server did not narrow the view (a
    /// ZenTao whose `bymodule` view works otherwise), and the board goes back to filtering what it reads.
    func checkModulePage(_ page: Outcome<ViewPage>, module: String?, bugs: Bool) {
        guard let module, case .success(let read) = page, boardModuleNames(bugs: bugs).value != nil else { return }
        let family = moduleFamily(module, bugs: bugs)
        if read.tickets.contains(where: { !family.contains(zentaoModuleOf($0) ?? "") }) { unnarrowedModuleViews.insert(bugs ? "bugs" : "tasks") }
    }

    /// Whether a load reads several pages at once to find what the filters keep (`PagedViewsController.isFiltered`).
    func scansPages(bugs: Bool) -> Bool { filterHidesTickets(bugs: bugs) || leader(bugs: bugs).isActive }
}

extension PagedViewLoads {
    /// These loads with the tickets of `more` loaded too. A view not read yet stays so: its cached tickets all show.
    func adding(_ more: [V: Set<String>]) -> PagedViewLoads {
        var out = self
        for (view, extra) in more where !extra.isEmpty {
            guard let known = out.ids[view], let loaded = known else { continue }
            out.ids[view] = .some(loaded.union(extra))
        }
        return out
    }
}
