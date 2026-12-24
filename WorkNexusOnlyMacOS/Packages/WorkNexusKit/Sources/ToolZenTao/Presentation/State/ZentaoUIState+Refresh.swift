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

    func noteBoardOpened(bugs: Bool) { boardReads[readKey(bugs)] = ZentaoBoardRead(at: Date()) }

    private func noteBoardRead(bugs: Bool, ok: Bool) {
        if ok { boardReads[readKey(bugs)] = ZentaoBoardRead(at: Date()) } else { boardReads[readKey(bugs)]?.failed = true }
    }

    /// Picks up tickets made or changed elsewhere on the boards on screen. A board on an execution or product reads
    /// its views again and keeps its place (`PagedViewsController.refreshHeads`): what is new joins it, and what left
    /// a view - closed, moved to another status or deleted on ZenTao - leaves the board. One on a team reads each of
    /// its people again (`refreshTeam`).
    public func refreshShownBoards() async {
        if taskBoard.isActive { await refreshBoard(bugs: false, whole: false) }
        if bugBoard.isActive { await refreshBoard(bugs: true, whole: false) }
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

    /// Of the Tasks board only the columns on screen are read: ZenTao answers a session's requests one at a time, so
    /// a column the status filter hides cost every refresh a request the user's own clicks waited behind. A column
    /// passed over is read when it is put on screen (`refreshColumnsPutOnScreen`).
    private func refreshBoard(bugs: Bool, whole: Bool) async {
        if team(bugs: bugs) != nil { await refreshTeam(bugs: bugs); return }
        if bugs {
            guard product != nil else { return }
            var ok = await bugStreams.refreshHeads(whole: whole)
            if bugModule != nil { ok = await bugModuleStreams.refreshHeads(whole: whole) && ok }
            noteBoardRead(bugs: true, ok: ok)
        } else {
            guard execution != nil else { return }
            let shown = Set(shownTaskColumns)
            taskHeadsSkipped.formUnion(Set(ZenTaoTaskColumn.allCases).subtracting(shown))
            noteBoardRead(bugs: false, ok: await refreshTaskHeads(shown, whole: whole))
            reloadTaskModuleCounts(whole ? .now : .refresh)
        }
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
