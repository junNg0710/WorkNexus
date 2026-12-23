/// Not in the Flutter app: the tickets picked on a board, and the bulk actions on them.
import CoreDomain
import Foundation

extension ZentaoUIState {
    /// The picked tickets that are on the board right now: a ticket a filter has since hidden is not acted on blind.
    func bulkTargets(bugs: Bool) -> [Ticket] {
        let board = bugs ? bugBoard : taskBoard
        return shownTickets(bugs: bugs).filter { board.selectedIds.contains($0.id) }
    }

    /// Every ticket the board shows, column by column.
    func shownTickets(bugs: Bool) -> [Ticket] {
        bugs ? ZentaoBoards.bugBoard(self).columns.flatMap(\.tickets) : ZentaoBoards.taskBoard(self).columns.flatMap(\.tickets)
    }

    func selectAllShown(bugs: Bool) { (bugs ? bugBoard : taskBoard).select(shownTickets(bugs: bugs).map(\.id)) }

    /// The tickets among `tickets` ZenTao lets be closed (a finished or cancelled task, a resolved bug).
    func closable(_ tickets: [Ticket]) -> [Ticket] { PlanBulkAction()(tickets, .close).tickets }

    /// A task column's "Close all": reads the pages of the column not loaded yet (so "all" is all of it), picks the
    /// tasks ZenTao lets be closed and asks for the close dialog, which says how many before anything changes.
    func closeAll(taskColumn column: ZenTaoTaskColumn) async {
        func shown() -> [Ticket] { ZentaoBoards.taskBoard(self).columns.first { $0.column == column }?.tickets ?? [] }
        for _ in 0..<Self.closeAllPageRounds where taskStream(column).hasMore && taskStream(column).failure == nil {
            let before = taskStream(column).page
            await taskStreamsInUse.loadMore(column, visible: shown().count)
            // Nothing read (a load already going on, or the scan gave up): go on with what is there.
            if taskStream(column).page == before { break }
            rescope()
        }
        await boardTakesIn(taskStream(column).ids, bugs: false)
        askToClose(shown(), bugs: false)
    }

    /// A bug column's "Close all", as the task one; the pages are those of the view the column draws on.
    func closeAll(bugColumn column: ZenTaoBugColumn) async {
        let view = ZenTaoBugStream.of(column, related: bugRelated)
        func shown() -> [Ticket] { ZentaoBoards.bugBoard(self).columns.first { $0.column == column }?.tickets ?? [] }
        for _ in 0..<Self.closeAllPageRounds where bugStream(column).hasMore && bugStream(column).failure == nil {
            let before = bugStream(column).page
            await bugStreamsInUse.loadMore(view, visible: zentaoBugVisible(ZentaoBoards.bugBoard(self), column: column, related: bugRelated))
            if bugStream(column).page == before { break }
            rescope()
        }
        await boardTakesIn(bugStream(column).ids, bugs: true)
        askToClose(shown(), bugs: true)
    }

    /// Waits for the board to hold the tickets `ids` names: a page read reaches it on a later turn (its scope) and
    /// through the store's watch (its tickets), and asking before that would leave the last page out of what is
    /// closed. Gives up after `closeAllSettleRounds` short waits and goes on with what the board has.
    func boardTakesIn(_ ids: Set<String>, bugs: Bool) async {
        let board = bugs ? bugBoard : taskBoard
        for round in 0...Self.closeAllSettleRounds {
            rescope()
            if ids.isSubset(of: Set(board.scoped.map(\.id))) || round == Self.closeAllSettleRounds { return }
            try? await Task.sleep(for: .milliseconds(20))
        }
    }
    static let closeAllSettleRounds = 50

    /// How many times "Close all" reads on for more pages before it settles for what it has.
    static let closeAllPageRounds = 40

    /// Picks the closable tickets of `tickets` and has the board's bulk bar open the close dialog for them.
    func askToClose(_ tickets: [Ticket], bugs: Bool) {
        let ids = closable(tickets).map(\.id)
        guard !ids.isEmpty else { return }
        (bugs ? bugBoard : taskBoard).select(ids)
        bulkRequest = ZentaoBulkRequest(bugs: bugs, dialog: .close)
    }

    func bulkOps() -> ZentaoBulkOps {
        let deps = deps
        return ZentaoBulkOps(workflow: deps.workflow, editor: deps.editor, assigner: { ticket, login, comment, left in
            await ZentaoAssignAction.run(deps: deps, ticket: ticket, assignee: login, comment: comment, left: left)
        })
    }
}

/// Who picked tickets can go to: the people of each of their teams (execution / product, read once each), else the
/// account's users when no team could be read.
struct ZentaoBulkAssignSource: Equatable {
    var teams: [String: [ProviderUser]]
    var fallback: [ProviderUser]
}

extension ZentaoUIState {
    /// Reads the teams of `tickets` one after another (ZenTao signs a burst of parallel requests out of each other).
    func bulkAssignSource(_ tickets: [Ticket]) async -> Outcome<ZentaoBulkAssignSource> {
        var firstOf: [String: Ticket] = [:]
        var keys: [String] = []
        for t in tickets { if let k = ZenTaoAssignTeams.key(t), firstOf[k] == nil { firstOf[k] = t; keys.append(k) } }
        var teams: [String: [ProviderUser]] = [:]
        for key in keys {
            guard let t = firstOf[key] else { continue }
            let read: Outcome<[ProviderUser]>? = switch t.providerEntity {
            case .zentaoTask(let e)?: await zentaoLinkId(e.execution).asyncMap { await deps.teamMembers.executionMembers(accountId: t.accountId, executionId: $0) }
            case .zentaoBug(let b)?: await zentaoLinkId(b.product).asyncMap { await deps.teamMembers.productMembers(accountId: t.accountId, productId: $0) }
            default: nil
            }
            if let list = read?.value, !list.isEmpty { teams[key] = list }
        }
        if !teams.isEmpty { return .success(ZentaoBulkAssignSource(teams: teams, fallback: [])) }
        guard let first = tickets.first, let account = await deps.account(id: first.accountId),
              let adapter = await deps.services.sync.adapter(for: account) else {
            return .failure(.auth("No stored credentials for this account"))
        }
        return await adapter.listUsers().map { ZentaoBulkAssignSource(teams: [:], fallback: $0) }
    }
}

private extension Optional {
    func asyncMap<T>(_ f: (Wrapped) async -> T) async -> T? {
        guard let v = self else { return nil }
        return await f(v)
    }
}
