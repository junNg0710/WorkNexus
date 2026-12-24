/// Not in the Flutter app.
import CoreDomain
import Foundation

/// Adding a module to the board on screen, and reading its module list again.
extension ZentaoUIState {
    /// Reads the module list of the board on screen again: a module made on ZenTao's site (or by someone else) shows
    /// without restarting the app. The list on screen stays until the new one is in.
    public func reloadModuleNames(bugs: Bool) {
        guard let (key, accountId, id) = moduleKey(bugs), !reloadingModules.contains(key) else { return }
        if !bugs { reloadTaskModuleCounts(.now) }
        guard moduleNames[key]?.value != nil else { loadModuleNames(bugs: bugs); return }
        reloadingModules.insert(key)
        Task {
            let paths: Outcome<[FormOption]>
            if bugs { paths = await deps.editor.bugModules(accountId: accountId, productId: id) }
            else { paths = await deps.editor.taskOptions(accountId: accountId, executionId: id).map(\.modules) }
            reloadingModules.remove(key)
            // A failed reload keeps what was listed: it is only out of date.
            if case .success(let list) = paths { setModules(list, key: key) }
        }
    }

    /// Whether the module list of the board on screen is being read again.
    public func isReloadingModules(bugs: Bool) -> Bool {
        moduleKey(bugs).map { reloadingModules.contains($0.key) } ?? false
    }

    /// Why `name` cannot be a new module under `parentId` (nil: at the top) of the board on screen, or nil.
    public func moduleNameProblem(_ name: String, parentId: String?, bugs: Bool) -> ZenTaoModuleNameProblem? {
        let paths = boardModuleNames(bugs: bugs).value ?? []
        return CheckZenTaoModuleName()(name, parentPath: paths.first { $0.id == parentId }?.path, paths: paths.map(\.path))
    }

    /// Adds module `name` under `parentId` (nil: at the top) to the product (bugs) or execution (tasks) on screen. The
    /// tree then lists it; nil, or why ZenTao did not take it.
    public func addModule(_ name: String, parentId: String?, bugs: Bool) async -> Failure? {
        guard let (key, accountId, id) = moduleKey(bugs) else { return .validation("No product or execution is open") }
        let paths = boardModuleNames(bugs: bugs).value ?? []
        let parent = paths.first { $0.id == parentId }.map { (id: $0.id, path: $0.path) }
        switch await AddZenTaoModule(deps.moduleEditor)(accountId: accountId, rootId: id, bugs: bugs, name: name, parent: parent,
                                                        paths: paths.map(\.path)) {
        case .success(let list):
            setModules(list, key: key)
            // A new module holds nothing yet: with the empty ones hidden it would not show, as if it had not been made.
            hideEmptyModules = false
            return nil
        case .failure(let f):
            return f
        }
    }

    /// Deletes module `id` of the board on screen, with the modules inside it; nil, or why ZenTao did not.
    public func deleteModule(_ id: String, bugs: Bool) async -> Failure? {
        guard let (key, accountId, rootId) = moduleKey(bugs) else { return .validation("No product or execution is open") }
        reloadingModules.insert(key)
        let result = await DeleteZenTaoModule(deps.moduleEditor)(accountId: accountId, rootId: rootId, bugs: bugs, moduleId: id)
        reloadingModules.remove(key)
        switch result {
        case .success(let list):
            setModules(list, key: key)
            // A pick of a module that is gone would show nothing.
            let board = bugs ? bugBoard : taskBoard
            let left = Set(list.map(\.value))
            if !Set(board.filter.modules).isSubset(of: left) { board.selectModule(nil) }
            return nil
        case .failure(let f):
            return f
        }
    }

    /// Whether module `id` can be dropped `drop` against `target` (nil: the top of the tree) and change something.
    public func canDropModule(_ id: String, onto target: String?, _ drop: ZenTaoModuleDrop, bugs: Bool) -> Bool {
        plannedMove(id, onto: target, drop, bugs: bugs) != nil
    }

    /// Moves module `id` as it was dropped against `target` (nil: the top of the tree); nil, or why ZenTao did not.
    public func moveModule(_ id: String, onto target: String?, _ drop: ZenTaoModuleDrop, bugs: Bool) async -> Failure? {
        guard let (key, accountId, rootId) = moduleKey(bugs) else { return .validation("No product or execution is open") }
        guard let move = plannedMove(id, onto: target, drop, bugs: bugs) else { return nil }
        reloadingModules.insert(key)
        let result = await MoveZenTaoModule(deps.moduleEditor)(accountId: accountId, rootId: rootId, bugs: bugs, move: move)
        reloadingModules.remove(key)
        switch result {
        case .success(let list):
            setModules(list, key: key)
            // Dropped into a folded module: it opens, so the module is seen where it went.
            if let parent = move.parentId { collapsedModules.remove(parent) }
            return nil
        case .failure(let f):
            // Part of it may have gone through (the parent, not the order): the tree shows what ZenTao has.
            reloadModuleNames(bugs: bugs)
            return f
        }
    }

    /// Moves module `id` one place up or down among the modules beside it; nil, or why ZenTao did not.
    public func moveModuleStep(_ id: String, up: Bool, bugs: Bool) async -> Failure? {
        guard let (target, drop) = stepTarget(id, up: up, bugs: bugs) else { return nil }
        return await moveModule(id, onto: target, drop, bugs: bugs)
    }

    /// Whether module `id` has a module beside it to go above (`up`) or below.
    public func canMoveModuleStep(_ id: String, up: Bool, bugs: Bool) -> Bool { stepTarget(id, up: up, bugs: bugs) != nil }

    private func stepTarget(_ id: String, up: Bool, bugs: Bool) -> (String, ZenTaoModuleDrop)? {
        let siblings = moduleSiblings(of: id, bugs: bugs)
        guard let at = siblings.firstIndex(of: id) else { return nil }
        if up { return at > 0 ? (siblings[at - 1], .before) : nil }
        return at + 1 < siblings.count ? (siblings[at + 1], .after) : nil
    }

    /// The module list of the board on screen as an index, built once per list and not at every question: the column
    /// footers and the tree ask it at each redraw.
    func moduleIndex(bugs: Bool) -> ZenTaoModuleIndex {
        guard let (key, _, _) = moduleKey(bugs), let paths = moduleNames[key]?.value else { return ZenTaoModuleIndex() }
        if let kept = moduleIndexes[key], kept.paths == paths { return kept.index }
        let index = ZenTaoModuleIndex(paths: paths.map { (id: $0.id, path: $0.path) })
        moduleIndexes[key] = (paths, index)
        return index
    }

    /// The module module `id` is in, by the paths; nil at the top.
    public func moduleParentId(_ id: String, bugs: Bool) -> String? { moduleIndex(bugs: bugs).parent[id] }

    /// The modules beside module `id` (it among them), in ZenTao's order.
    func moduleSiblings(of id: String, bugs: Bool) -> [String] {
        let paths = boardModuleNames(bugs: bugs).value ?? []
        let index = moduleIndex(bugs: bugs)
        guard paths.contains(where: { $0.id == id }) else { return [] }
        let parent = index.parent[id]
        return paths.map(\.id).filter { index.parent[$0] == parent }
    }

    /// The ids of the modules that have modules inside them: what "Fold all" folds.
    public func modulesWithChildren(bugs: Bool) -> Set<String> { moduleIndex(bugs: bugs).withChildren }

    /// Module `id` as ZenTao's edit page has it, to change it.
    public func moduleForm(_ id: String, bugs: Bool) async -> Outcome<ZenTaoModuleForm> {
        guard let (_, accountId, rootId) = moduleKey(bugs) else { return .failure(.validation("No product or execution is open")) }
        return await deps.moduleEditor.moduleForm(accountId: accountId, rootId: rootId, bugs: bugs, moduleId: id)
    }

    /// Why module `id` cannot be named `name` under `parentId`, or nil (its own name is no clash).
    public func moduleRenameProblem(_ id: String, name: String, parentId: String?, bugs: Bool) -> ZenTaoModuleNameProblem? {
        let paths = (boardModuleNames(bugs: bugs).value ?? []).filter { $0.id != id }
        return CheckZenTaoModuleName()(name, parentPath: paths.first { $0.id == parentId }?.path, paths: paths.map(\.path))
    }

    /// Saves `changes` to module `id`; nil, or why ZenTao did not take them.
    public func saveModule(_ id: String, changes: ZenTaoModuleChanges, bugs: Bool) async -> Failure? {
        guard let (key, accountId, rootId) = moduleKey(bugs) else { return .validation("No product or execution is open") }
        if let problem = moduleRenameProblem(id, name: changes.name, parentId: changes.parentId, bugs: bugs) {
            return .validation(AddZenTaoModule.message(problem))
        }
        reloadingModules.insert(key)
        let result = await deps.moduleEditor.saveModule(accountId: accountId, rootId: rootId, bugs: bugs, moduleId: id, changes: changes)
        reloadingModules.remove(key)
        switch result {
        case .success(let list):
            setModules(list, key: key)
            if let parent = changes.parentId { collapsedModules.remove(parent) }
            return nil
        case .failure(let f):
            reloadModuleNames(bugs: bugs)
            return f
        }
    }

    /// Module `id`'s page on ZenTao's site (the board's module page, opened at it).
    public func moduleWebURL(_ id: String, bugs: Bool) async -> URL? {
        guard let (_, accountId, rootId) = moduleKey(bugs), let base = await deps.account(id: accountId)?.baseUrl, !base.isEmpty else { return nil }
        let root = base.hasSuffix("/") ? String(base.dropLast()) : base
        return URL(string: bugs ? "\(root)/tree-browse-\(rootId)-bug-\(id).html" : "\(root)/tree-browsetask-\(rootId)-0-\(id).html")
    }

    private func plannedMove(_ id: String, onto target: String?, _ drop: ZenTaoModuleDrop, bugs: Bool) -> ZenTaoModuleMove? {
        let paths = boardModuleNames(bugs: bugs).value ?? []
        return PlanZenTaoModuleMove()(id, onto: target, drop, paths: paths.map { (id: $0.id, path: $0.path) })
    }

    private func setModules(_ list: [FormOption], key: String) {
        moduleNames[key] = .loaded(list.map { ZentaoModulePath(id: $0.value, path: Self.stripLeadingSlash($0.label)) })
    }
}
