/// Ported from: lib/tools/zentao/presentation/providers/{zentao_board_providers,bug_module_names_provider,
/// task_module_names_provider,zentao_module_tree_provider,zentao_facet_catalog_provider}.dart and the
/// `select_bug_board_product` / `open_execution_board` util. The session state of the ZenTao tool: which product /
/// execution is open, the tab strips, the sidebar's expanded folders, and the cached-then-fresh source lists.
import CoreDomain
import CoreTools
import Foundation
import Observation
import SharedKit

@MainActor @Observable
public final class ZentaoUIState {
    @ObservationIgnored public let deps: ZentaoDependencies
    /// The two boards (one `BoardController` each, so each keeps its own filter memory).
    @ObservationIgnored public let taskBoard: BoardController
    @ObservationIgnored public let bugBoard: BoardController
    @ObservationIgnored public let bugStreams: PagedViewsController<ZenTaoBugStream>
    @ObservationIgnored public let taskStreams: PagedViewsController<ZenTaoTaskColumn>
    /// The same views narrowed by ZenTao to the one module picked on a board (`ZentaoUIState+ModuleStreams`).
    @ObservationIgnored public let bugModuleStreams: PagedViewsController<ZenTaoBugStream>
    @ObservationIgnored public let taskModuleStreams: PagedViewsController<ZenTaoTaskColumn>
    /// The module each board's module views are read for; nil while the board draws on the whole product / execution.
    public internal(set) var bugModule: String?
    public internal(set) var taskModule: String?
    /// What the module views of the modules picked before loaded, by view: they stay on the board and in the counts.
    var bugModuleKept: [ZenTaoBugStream: Set<String>] = [:]
    /// Boards (`"bugs"` / `"tasks"`) whose module views came back with other modules' tickets: a server that does not
    /// narrow them, so the board filters what it reads as it did before.
    var unnarrowedModuleViews: Set<String> = []
    /// How many tasks each module of the open execution holds in each column, counted by ZenTao (`+ModuleCounts`).
    public internal(set) var taskModuleCounts: [ZenTaoTaskColumn: [String: Int]] = [:]
    @ObservationIgnored var taskModuleCountsRun = ModuleCountsRun()
    var taskModuleKept: [ZenTaoTaskColumn: Set<String>] = [:]
    /// What each board derives from its tickets, kept until an input changes (`ZentaoBoardCache`).
    @ObservationIgnored let taskCache = ZentaoBoardCache()
    @ObservationIgnored let bugCache = ZentaoBoardCache()

    // MARK: Selection
    public internal(set) var product: ZentaoProductSelection?
    public internal(set) var execution: ZentaoExecutionSelection?
    /// The bug board's browse tab; `relatedToMe` feeds every column from one merged view.
    public internal(set) var bugTab: ZenTaoBugBrowseType = .unclosed
    /// The team leader's filter of each board (people, quick chips, keyword), by `BoardController.currentBoardKey`.
    public internal(set) var leaders: [String: ZenTaoLeaderFilter] = [:]
    /// The team groups saved for each account (watched from the store once an account's board opens).
    public internal(set) var teamGroups: [String: [ZenTaoTeamGroup]] = [:]
    /// The teams ZenTao's departments give each account (read once an account's board opens).
    public internal(set) var departmentTeams: [String: ZentaoLoad<[ZenTaoDepartmentTeam]>] = [:]
    /// Bumped when the pinned teams change, so the Team menu reads them again.
    var pinnedTeamsRevision = 0
    /// The team a board shows instead of one execution / product, with what was read of each person.
    public internal(set) var taskTeam: ZentaoTeamScope?
    public internal(set) var bugTeam: ZentaoTeamScope?
    /// Bumped when a board's team changes, so reads of the team shown before are dropped (one per board).
    var taskTeamGeneration = 0
    var bugTeamGeneration = 0
    /// `accountId|tasks` / `accountId|bugs` boards that were opened on their remembered scope this session.
    var appliedDefaultScopes: Set<String> = []
    /// Bumped when the pinned people change, so the people strip reads them again.
    var pinnedPeopleRevision = 0
    var observedTeamAccounts: Set<String> = []
    /// A bulk dialog asked for from a card's menu; the bar of the board it names opens it and clears this.
    var bulkRequest: ZentaoBulkRequest?
    /// Cards dropped on a person of the people strip; the bar of the board it names assigns them and clears this.
    var bulkDrop: ZentaoBulkDrop?
    /// A card is being dragged (not a person chip): a person chip under it reads as "assign to", not "move before".
    var draggingTickets = false
    /// Boards (`"bugs"` / `"tasks"`) whose views the leader asked to load whole, so the counts cover everything.
    public internal(set) var loadingEverything: Set<String> = []
    /// The boards the Refresh button is reading again ("bugs" / "tasks"), and when each was last read from ZenTao.
    public internal(set) var refreshing: Set<String> = []
    public internal(set) var boardReads: [String: ZentaoBoardRead] = [:]
    /// When a read of each board from ZenTao last began, whoever asked for it (`boardAsked`), and the boards one of
    /// `refreshBoardIfDue`'s reads is under way for.
    @ObservationIgnored var boardAsks: [String: Date] = [:]
    @ObservationIgnored var boardsBeingRead: Set<String> = []
    public var hideEmptyModules = false
    /// Table sorts (kept for the session, apart for tasks and bugs).
    public var taskSort = TicketSort.newest
    public var bugSort = TicketSort.newest
    /// Whether each section shows as the list (table): the views are then fetched in the table's order.
    public var taskListMode = false
    public var bugListMode = false

    // MARK: Sidebar expansion (kept here so the pane survives being rebuilt on a section / account switch)
    public var projectsGroupExpanded: Set<String> = []
    public var executionsGroupExpanded: Set<String> = []
    /// `accountId:projectId` of the projects whose executions are open.
    public var expandedProjects: Set<String> = []
    public var collapsedProjectSets: Set<String> = []
    public var collapsedProductSets: Set<String> = []
    /// The ids of the modules folded in the module tree: the modules inside them are not listed.
    public var collapsedModules: Set<String> = []

    // MARK: Source lists (cached first, then fresh)
    public internal(set) var products: [String: ZentaoLoad<[ProviderProduct]>] = [:]
    public internal(set) var projects: [String: ZentaoLoad<[ProviderProject]>] = [:]
    public internal(set) var executions: [String: ZentaoLoad<[ProviderExecution]>] = [:]
    /// Where each of those lists stands with ZenTao this session (`+Executions`), and the accounts whose lists on disk
    /// were asked for (false) and are now on screen (true).
    var executionReads: [String: ZentaoExecutionRead] = [:]
    var executionCaches: [String: Bool] = [:]
    /// `accountId:executionId` of the execution the Tasks board opened by itself from a list on disk, until ZenTao lists it.
    @ObservationIgnored var unconfirmedExecution: String?
    /// Module id + path in ZenTao's order, per `b:account:product` / `t:account:execution`.
    public internal(set) var moduleNames: [String: ZentaoLoad<[ZentaoModulePath]>] = [:]
    /// The module lists (by the same keys) being read again while the old one stays on screen.
    var reloadingModules: Set<String> = []
    /// The task columns a refresh did not read because the status filter hid them.
    @ObservationIgnored var taskHeadsSkipped: Set<ZenTaoTaskColumn> = []
    /// Each module list read into an index (`moduleIndex`), with the list it was built from.
    @ObservationIgnored var moduleIndexes: [String: (paths: [ZentaoModulePath], index: ZenTaoModuleIndex)] = [:]
    /// The people of each board's product / execution or team (the facet catalog's choices, the people strip), kept apart:
    /// the Bugs board, mounted behind Tasks, must not swap its product's people into the team Tasks shows.
    var taskMembers: [ProviderUser] = []
    var bugMembers: [ProviderUser] = []
    /// What each board's people were read for (`t:…` / `b:…`, or `team:<id>`).
    var taskMembersFor: String?
    var bugMembersFor: String?
    var observing = false

    public init(deps: ZentaoDependencies) {
        self.deps = deps
        let registry = deps.registry()
        taskBoard = BoardController(services: deps.services, nav: deps.nav, registry: registry)
        bugBoard = BoardController(services: deps.services, nav: deps.nav, registry: registry)
        let box = WeakBox<ZentaoUIState>()
        bugStreams = PagedViewsController<ZenTaoBugStream>(
            isFiltered: { box.value.map { $0.bugBoard.filter.narrowsTickets || $0.leader(bugs: true).isActive } ?? false },
            fetchPage: { view, page, limit, cancel in
                await box.value?.fetchBugPage(view, page: page, limit: limit, cancel: cancel) ?? .failure(.cancelled("closed"))
            })
        taskStreams = PagedViewsController<ZenTaoTaskColumn>(
            isFiltered: { box.value.map { $0.taskBoard.filter.narrowsTickets || $0.leader(bugs: false).isActive } ?? false },
            fetchPage: { view, page, limit, cancel in
                await box.value?.fetchTaskPage(view, page: page, limit: limit, cancel: cancel) ?? .failure(.cancelled("closed"))
            })
        bugModuleStreams = PagedViewsController<ZenTaoBugStream>(
            isFiltered: { box.value?.scansPages(bugs: true) ?? false },
            fetchPage: { view, page, limit, cancel in
                await box.value?.fetchModulePage(bugs: view, tasks: nil, page: page, limit: limit, cancel: cancel) ?? .failure(.cancelled("closed"))
            })
        taskModuleStreams = PagedViewsController<ZenTaoTaskColumn>(
            isFiltered: { box.value?.scansPages(bugs: false) ?? false },
            fetchPage: { view, page, limit, cancel in
                await box.value?.fetchModulePage(bugs: nil, tasks: view, page: page, limit: limit, cancel: cancel) ?? .failure(.cancelled("closed"))
            })
        box.value = self
        taskBoard.scopeTickets = { [weak self] in self?.scopeTasks($0) ?? [] }
        bugBoard.scopeTickets = { [weak self] in self?.scopeBugs($0) ?? [] }
        // ⌘K searches the whole account (every execution / product cached), and an id nothing cached has is fetched.
        taskBoard.searchPool = { [weak self] in self?.accountZenTaoTickets($0) ?? [] }
        bugBoard.searchPool = { [weak self] in self?.accountZenTaoTickets($0) ?? [] }
        taskBoard.fetchTicketByKey = { [weak self] key in await self?.fetchByKey(key, bugsFirst: false) }
        bugBoard.fetchTicketByKey = { [weak self] key in await self?.fetchByKey(key, bugsFirst: true) }
        taskBoard.facetScope = .task
        bugBoard.facetScope = .bug
        taskBoard.perfName = "zentao tasks"; bugBoard.perfName = "zentao bugs"
        bugBoard.usesFacetFilters = true
        taskBoard.usesFacetFilters = true
    }

    /// Starts the boards' DB watches and re-scopes them whenever a paged view loads something.
    public func start() {
        taskBoard.start(); bugBoard.start()
        guard !observing else { return }
        observing = true
        observeStreams()
    }

    private func observeStreams() {
        withObservationTracking {
            _ = bugStreams.loads; _ = taskStreams.loads
            _ = bugModuleStreams.loads; _ = taskModuleStreams.loads
            // A module picked or dropped, or a team opened: the module views follow.
            _ = bugBoard.filter.modules; _ = taskBoard.filter.modules; _ = bugTeam == nil; _ = taskTeam == nil; _ = product; _ = execution
            // A column put on screen: the module tree counts it too.
            _ = taskBoard.filter.zentaoStatuses
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.syncModuleStreams(); self?.countShownTaskColumns(); self?.refreshColumnsPutOnScreen(); self?.rescope(); self?.observeStreams()
            }
        }
    }

    /// Re-runs both boards' scoping (selection or loaded pages changed).
    public func rescope() {
        taskBoard.scopeTickets = { [weak self] in self?.scopeTasks($0) ?? [] }
        bugBoard.scopeTickets = { [weak self] in self?.scopeBugs($0) ?? [] }
    }

    // MARK: Opening boards

    /// Opens `product`'s bug board: its scope, its selection and its own filter. The Tasks board keeps its execution.
    public func openProduct(_ p: ProviderProduct) {
        closeTeam(bugs: true)
        deps.nav.setScope(p.id, accountId: p.accountId)
        selectProduct(p)
        bugBoard.openBoard(bugBoard.currentBoardKey)
        rescope()
        readAgainIfDue(bugs: true)   // picked again, its pages were kept: what was filed meanwhile comes in
    }

    /// Opens `execution`'s task board (the sidebar's and a ticket's Execution field's way in).
    public func openExecution(_ e: ProviderExecution) {
        unconfirmedExecution = nil
        closeTeam(bugs: false)
        deps.nav.select(.account(e.accountId))
        deps.nav.setSection(ZentaoSection.tasks, accountId: e.accountId)
        deps.nav.setScope(e.id, accountId: e.accountId)
        product = nil
        selectExecution(e)
        taskBoard.openBoard(taskBoard.currentBoardKey)
        rescope()
        readAgainIfDue(bugs: false)
    }

    /// The open board's selection stays when it is picked again, so its loaded pages are kept.
    func selectProduct(_ p: ProviderProduct) {
        guard product?.accountId != p.accountId || product?.productId != p.id else { return }
        product = ZentaoProductSelection(accountId: p.accountId, productId: p.id, productName: p.name)
        reopenBugStreams()
    }

    func selectExecution(_ e: ProviderExecution) {
        guard execution?.accountId != e.accountId || execution?.executionId != e.id else { return }
        execution = ZentaoExecutionSelection(accountId: e.accountId, projectId: e.projectId, executionId: e.id, executionName: e.name)
        reopenTaskStreams()
        reloadTaskModuleCounts(.newExecution)
    }

    public func clearProduct() { if product != nil { product = nil; reopenBugStreams(); rescope() } }
    public func clearExecution() { if execution != nil { execution = nil; reopenTaskStreams(); reloadTaskModuleCounts(.newExecution); rescope() } }

    public func setBugTab(_ tab: ZenTaoBugBrowseType) {
        guard tab != bugTab else { return }
        let relatedChanged = (tab == .relatedToMe) != bugRelated
        bugTab = tab
        if relatedChanged { reopenBugStreams() }
        // The Closed column draws on the all-bugs view, which only loads once the tab that shows it is open.
        let streams = bugStreamsInUse
        if tab == .all, streams.views[.all]?.started != true { Task { await streams.loadMore(.all) } }
        rescope()
    }

    public var bugRelated: Bool { bugTab == .relatedToMe }

    /// The order a board's views are fetched in: the table's sort while the section shows as a list, else newest first.
    /// Sorting by status orders the views, not the tickets within one, so each view is still fetched newest first.
    func fetchSort(_ list: Bool, _ chosen: TicketSort) -> TicketSort {
        let sort = list ? chosen : .newest
        return sort.field == .status ? .newest : sort
    }
    var bugFetchSort: TicketSort { fetchSort(bugListMode, bugSort) }
    var taskFetchSort: TicketSort { fetchSort(taskListMode, taskSort) }
    private var lastFetchSorts: [TicketSort] = []

    /// Call when the layout or a table sort changed: a new order starts every view over from its first page.
    public func refreshFetchSorts() {
        let now = [bugFetchSort, taskFetchSort]
        guard !lastFetchSorts.isEmpty, now != lastFetchSorts else { lastFetchSorts = now; return }
        if now[0] != lastFetchSorts[0] { reopenBugStreams() }
        if now[1] != lastFetchSorts[1] { reopenTaskStreams() }
        lastFetchSorts = now
    }
}
