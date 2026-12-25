/// Not in the Flutter app (its boards were read again only on demand, each time from their first page).
import CoreDomain
import Foundation
import SharedKit

/// When a board was last read from ZenTao, and whether a read tried since could not be made: what the board shows is
/// then as old as `at`.
public struct ZentaoBoardRead: Equatable, Sendable {
    public var at: Date
    public var failed = false
}

extension ZentaoUIState {
    private func readKey(_ bugs: Bool) -> String { bugs ? "bugs" : "tasks" }

    /// When the board was last read from ZenTao. Nil on a team's board: its people are read one by one, and
    /// `ZentaoTeamStatus` says how that went.
    public func boardRead(bugs: Bool) -> ZentaoBoardRead? { team(bugs: bugs) == nil ? boardReads[readKey(bugs)] : nil }

    /// Whether the Refresh button's read of the board is under way.
    public func isRefreshing(bugs: Bool) -> Bool { refreshing.contains(readKey(bugs)) }

    func noteBoardOpened(bugs: Bool) { boardReads[readKey(bugs)] = ZentaoBoardRead(at: Date()); noteBoardAsked(bugs: bugs) }

    /// A read of the board from ZenTao begins: its opening, the Refresh button, a team's round or an automatic read.
    func noteBoardAsked(bugs: Bool, at now: Date = Date()) { boardAsks[readKey(bugs)] = now }

    /// When a read of the board last began. Unlike `boardRead` it is kept for a team's board too.
    func boardAsked(bugs: Bool) -> Date? { boardAsks[readKey(bugs)] }

    /// Reads the board again unless a read of it began less than `gap` ago, or one of these reads is under way.
    ///
    /// A board left for another place stays in memory as it was: coming back to it showed what it held then, and the
    /// timer of `ZentaoAutoRefresh` started over at each return - someone who went to and fro between Tasks and Bugs
    /// never got a read at all. So a return reads at once (`gap` only spares ZenTao a second read in a row), and so do
    /// a return to the app, a click on the rail button of the place already on screen, and picking again the
    /// execution or product the board is on (its pages are kept, `selectProduct`).
    /// - Parameters:
    ///   - gap: 0 reads whatever the last read's age (the timer's turn).
    ///   - login: the reader's own login: on a team's board their work is read before the others'.
    /// - Returns: whether ZenTao was asked (not for a board with nothing chosen yet, or a team being read already).
    @discardableResult
    public func refreshBoardIfDue(bugs: Bool, after gap: TimeInterval = 0, first login: String? = nil, now: Date = Date()) async -> Bool {
        let key = readKey(bugs)
        guard !boardsBeingRead.contains(key) else { return false }
        if let asked = boardAsks[key], now.timeIntervalSince(asked) < gap { return false }
        boardsBeingRead.insert(key)
        defer { boardsBeingRead.remove(key) }
        return await refreshBoard(bugs: bugs, whole: false, first: login, at: now)
    }

    /// A return to the board - from another place, by a click on its rail button, by picking again the execution or
    /// product it shows, from a team back to its own scope - reads it again unless a read began within this: it only
    /// keeps two reads from following each other.
    static let returnGap: TimeInterval = 15

    /// `refreshBoardIfDue` for a view or a click: on a task of its own, so leaving the board does not cut the read
    /// short (it would be told as one that failed), and not while the Mac has no network.
    func readAgainIfDue(bugs: Bool, after gap: TimeInterval = ZentaoUIState.returnGap, first login: String? = nil) {
        guard Connectivity.isOnline else { return }
        Task { await refreshBoardIfDue(bugs: bugs, after: gap, first: login) }
    }

    /// The team on show is put away: the board under it is as it was when it was last read itself, however lately
    /// the team was.
    func noteTeamClosed(bugs: Bool) {
        boardAsks[readKey(bugs)] = boardReads[readKey(bugs)]?.at
        readAgainIfDue(bugs: bugs)
    }

    private func noteBoardRead(bugs: Bool, ok: Bool) {
        if ok { boardReads[readKey(bugs)] = ZentaoBoardRead(at: Date()) } else { boardReads[readKey(bugs)]?.failed = true }
    }


    /// The Refresh button. The board is read again where it stands: its cards stay on screen and its loaded pages stay
    /// loaded, where starting over emptied the board and lost the user's place. Every loaded page is read (`whole`),
    /// so the board ends up as ZenTao has it. A board that could not be loaded at all starts over.
    public func refreshByHand(bugs: Bool) {
        let key = readKey(bugs)
        if team(bugs: bugs) != nil {
            loadTeam(bugs: bugs, only: nil)
        } else if (bugs ? bugSlice : taskSlice).failure != nil {
            if bugs { reopenBugStreams() } else { reopenTaskStreams() }
        } else if !refreshing.contains(key) {
            refreshing.insert(key)
            // Tickets kept from the modules picked before cannot be read again: they go, as when the board started over.
            if bugs { bugModuleKept = [:] } else { taskModuleKept = [:] }
            Task {
                await refreshBoard(bugs: bugs, whole: true)
                refreshing.remove(key)
            }
        }
        // Modules made on ZenTao's site since the list was read come in with the same refresh.
        reloadModuleNames(bugs: bugs)
    }

    /// After a bulk change made here: the board is read again at once rather than at its next turn. Not a team's
    /// board, whose read asks ZenTao for every person.
    func refreshAfterBulk(bugs: Bool) {
        guard team(bugs: bugs) == nil else { return }
        Task { await refreshBoard(bugs: bugs, whole: false) }
    }

    /// Picks up tickets made or changed elsewhere. A board on an execution or product reads its views again and keeps
    /// its place (`PagedViewsController.refreshHeads`): what is new joins it, and what left a view - closed, moved to
    /// another status or deleted on ZenTao - leaves the board. One on a team reads each of its people again
    /// (`refreshTeam`).
    ///
    /// Of the Tasks board only the columns on screen are read: ZenTao answers a session's requests one at a time, so
    /// a column the status filter hides cost every refresh a request the user's own clicks waited behind. A column
    /// passed over is read when it is put on screen (`refreshColumnsPutOnScreen`).
    /// - Returns: whether ZenTao was asked.
    @discardableResult
    private func refreshBoard(bugs: Bool, whole: Bool, first login: String? = nil, at now: Date = Date()) async -> Bool {
        if let scope = team(bugs: bugs) {
            // A read of the team is under way (it was just opened, or its last round has not ended).
            guard !scope.isLoading else { return false }
            noteBoardAsked(bugs: bugs, at: now)
            await refreshTeam(bugs: bugs, first: login)
            return true
        }
        if bugs {
            guard product != nil else { return false }
            noteBoardAsked(bugs: true, at: now)
            var ok = await bugStreams.refreshHeads(whole: whole)
            if bugModule != nil { ok = await bugModuleStreams.refreshHeads(whole: whole) && ok }
            noteBoardRead(bugs: true, ok: ok)
        } else {
            guard execution != nil else { return false }
            noteBoardAsked(bugs: false, at: now)
            let shown = Set(shownTaskColumns)
            taskHeadsSkipped.formUnion(Set(ZenTaoTaskColumn.allCases).subtracting(shown))
            noteBoardRead(bugs: false, ok: await refreshTaskHeads(shown, whole: whole))
            reloadTaskModuleCounts(whole ? .now : .refresh)
        }
        return true
    }

    private func refreshTaskHeads(_ columns: Set<ZenTaoTaskColumn>, whole: Bool = false) async -> Bool {
        var ok = await taskStreams.refreshHeads(only: columns, whole: whole)
        if taskModule != nil { ok = await taskModuleStreams.refreshHeads(only: columns, whole: whole) && ok }
        return ok
    }

    /// Reads again the columns a refresh passed over while the status filter hid them, now that they show.
    func refreshColumnsPutOnScreen() {
        let due = taskHeadsSkipped.intersection(shownTaskColumns)
        guard !due.isEmpty else { return }
        taskHeadsSkipped.subtract(due)
        guard execution != nil, taskTeam == nil else { return }
        Task { _ = await refreshTaskHeads(due) }
    }
}
