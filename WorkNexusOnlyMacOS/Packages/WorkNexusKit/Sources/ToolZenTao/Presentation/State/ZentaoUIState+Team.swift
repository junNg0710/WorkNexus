/// Not in the Flutter app: team groups and the boards that show one.
import CoreDomain
import Foundation
import SharedKit

extension ZentaoUIState {
    /// Most tickets read per person and kind (five pages of a hundred).
    static let teamReadCap = 500

    public func team(bugs: Bool) -> ZentaoTeamScope? { bugs ? bugTeam : taskTeam }

    private func setTeam(_ scope: ZentaoTeamScope?, bugs: Bool) { if bugs { bugTeam = scope } else { taskTeam = scope } }

    // MARK: Saved groups

    /// Starts watching `accountId`'s saved groups (once); a group that is edited or removed updates or closes the team on show.
    public func loadTeamGroups(_ accountId: String) {
        guard observedTeamAccounts.insert(accountId).inserted else { return }
        let stream = deps.teamGroups.watchGroups(accountId: accountId)
        Task {
            for await groups in stream {
                let known = Set((teamGroups[accountId] ?? []).map(\.id))
                teamGroups[accountId] = groups
                for bugs in [false, true] {
                    guard var scope = team(bugs: bugs), scope.accountId == accountId else { continue }
                    if let fresh = groups.first(where: { $0.id == scope.group.id }) {
                        guard fresh != scope.group else { continue }
                        let added = Set(fresh.members.map(\.login)).subtracting(scope.logins)
                        scope.group = fresh
                        setTeam(scope, bugs: bugs)
                        setBoardMembers(fresh.members.map { ProviderUser(account: $0.login, displayName: $0.name) }, bugs: bugs)
                        if !added.isEmpty { loadTeam(bugs: bugs, only: added) } else { rescope() }
                    } else if known.contains(scope.group.id) {
                        // The group was there and is gone: deleted. (One never seen is just not stored yet.)
                        closeTeam(bugs: bugs, remember: false)
                    }
                }
            }
        }
    }

    public func saveTeamGroup(_ group: ZenTaoTeamGroup) async -> Outcome<Void> { await deps.teamGroups.save(group) }
    public func deleteTeamGroup(_ id: String) async -> Outcome<Void> { await deps.teamGroups.delete(id: id) }

    // MARK: Showing a team

    /// Shows `group` on the Tasks (or Bugs) board instead of its execution (product) and reads each person's work.
    /// `remember`: kept as the board's scope for the next launch (the user picked it).
    public func openTeam(_ group: ZenTaoTeamGroup, bugs: Bool, remember: Bool = true) {
        if remember { deps.boardScopes.setChoice(group.isOnlyMe ? .onlyMe : .team(id: group.id), accountId: group.accountId, bugs: bugs) }
        bumpTeamGeneration(bugs: bugs)   // reads of a team shown before are dropped
        var scope = ZentaoTeamScope(group: group)
        for m in group.members { scope.loads[m.login] = .loading }
        setTeam(scope, bugs: bugs)
        setBoardMembers(group.members.map { ProviderUser(account: $0.login, displayName: $0.name) }, bugs: bugs)
        setMembersFor("team:\(group.id)", bugs: bugs)
        (bugs ? bugBoard : taskBoard).clearSelection()
        rescope()
        loadTeam(bugs: bugs, only: nil)
    }

    /// Back to the execution (product) the board was on. `remember`: kept as the board's scope for the next launch.
    public func closeTeam(bugs: Bool, remember: Bool = true) {
        guard let open = team(bugs: bugs) else { return }
        if remember { deps.boardScopes.setChoice(.scope, accountId: open.accountId, bugs: bugs) }
        bumpTeamGeneration(bugs: bugs)
        setTeam(nil, bugs: bugs)
        setMembersFor(nil, bugs: bugs)
        (bugs ? bugBoard : taskBoard).clearSelection()
        rescope()
        loadBoardMembers(bugs: bugs)
        noteTeamClosed(bugs: bugs)
    }

    /// Reads the work of the team's people (`only` those logins, else all) three at a time; each one's read is kept as it ends.
    public func loadTeam(bugs: Bool, only: Set<String>?) {
        guard let scope = team(bugs: bugs) else { return }
        if only == nil { noteBoardAsked(bugs: bugs) }
        let generation = teamGeneration(bugs: bugs)
        let logins = scope.logins.filter { only?.contains($0) ?? true }
        for l in logins { updateTeam(bugs: bugs) { $0.loads[l] = .loading } }
        Task { await readTeam(logins, accountId: scope.accountId, bugs: bugs, generation: generation, quiet: false) }
    }

    /// Reads the team on show again without the board saying it is loading (`ZentaoAutoRefresh`): tickets filed or handed
    /// to its people come in, ones a person no longer holds leave. A person who cannot be read keeps what was shown.
    /// Nothing while a read is under way.
    /// - Parameter login: the reader's own login. Their work is read first and alone, the others after it three at a
    ///   time: of requests sent together ZenTao may answer any before the others.
    public func refreshTeam(bugs: Bool, first login: String? = nil) async {
        guard let scope = team(bugs: bugs), !scope.isLoading else { return }
        let generation = teamGeneration(bugs: bugs)
        var people = Self.readOrder(scope.logins, first: login)[...]
        if let login, let own = people.first, own.caseInsensitiveCompare(login) == .orderedSame {
            await read(own, accountId: scope.accountId, bugs: bugs, generation: generation, pages: deps.viewPages, quiet: true)
            people = people.dropFirst()
        }
        await readTeam(Array(people), accountId: scope.accountId, bugs: bugs, generation: generation, quiet: true)
    }

    /// The order a team's people are read in: `login` first, the others as the team lists them. ZenTao answers one
    /// request at a time, so a team's round takes it a while, and what the reader waits for is mostly their own work.
    /// Logins are matched case aside, as ZenTao signs in.
    static func readOrder(_ logins: [String], first login: String?) -> [String] {
        guard let login, let at = logins.firstIndex(where: { $0.caseInsensitiveCompare(login) == .orderedSame }), at > 0 else { return logins }
        var order = logins
        order.insert(order.remove(at: at), at: 0)
        return order
    }

    private func readTeam(_ logins: [String], accountId: String, bugs: Bool, generation: Int, quiet: Bool) async {
        let pages = deps.viewPages
        await PerformanceLog.measure("zentao: read the work of \(logins.count) people (\(bugs ? "bugs" : "tasks"))", slowerThan: 3) {
            await withTaskGroup(of: Void.self) { group in
                var pending = logins[...]
                func next() {
                    guard let login = pending.popFirst() else { return }
                    group.addTask { await self.read(login, accountId: accountId, bugs: bugs, generation: generation, pages: pages, quiet: quiet) }
                }
                for _ in 0..<3 { next() }
                while await group.next() != nil { next() }
            }
        }
    }

    private func read(_ login: String, accountId: String, bugs: Bool, generation: Int, pages: ZenTaoViewPages, quiet: Bool) async {
        let result = await pages.syncAssignedWork(accountId: accountId, login: login, bugs: bugs, cap: Self.teamReadCap, cancel: nil)
        // The team changed meanwhile.
        guard generation == teamGeneration(bugs: bugs), let before = team(bugs: bugs) else { return }
        updateTeam(bugs: bugs) { scope in
            switch result {
            case .success(let work):
                scope.loads[login] = .loaded(count: work.ids.count, total: work.total, truncated: work.truncated)
                scope.take(work.ids, of: login, whole: !work.truncated)
                // ZenTao writes the login otherwise ("JunNg" for "junng"): the person goes by that, as their tickets do.
                if let real = work.login, real != login { scope.rename(login, to: real) }
            case .failure(let f):
                // A quiet read that fails leaves the person as shown; the next one asks again.
                guard !quiet else { return }
                Diagnostics.error("zentao", "Reading the \(bugs ? "bugs" : "tasks") of \(login) failed: \(f.message)")
                scope.loads[login] = .failed(f.message)
            }
        }
        // The same tickets as before: the board is left alone (a ticket that changed arrives through the store).
        if team(bugs: bugs) != before { rescope() }
    }

    private func updateTeam(bugs: Bool, _ change: (inout ZentaoTeamScope) -> Void) {
        guard var scope = team(bugs: bugs) else { return }
        let members = scope.group.members
        let before = scope
        change(&scope)
        guard scope != before else { return }
        setTeam(scope, bugs: bugs)
        if scope.group.members != members {
            setBoardMembers(scope.group.members.map { ProviderUser(account: $0.login, displayName: $0.name) }, bugs: bugs)
        }
    }

    private func teamGeneration(bugs: Bool) -> Int { bugs ? bugTeamGeneration : taskTeamGeneration }
    private func bumpTeamGeneration(bugs: Bool) { if bugs { bugTeamGeneration += 1 } else { taskTeamGeneration += 1 } }
}
