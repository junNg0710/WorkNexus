import CoreDomain
import Foundation

/// Not in the Flutter app: a status view narrowed to one module, so a module's tickets come without reading the whole
/// product or execution.
///
/// ZenTao has no address for "this status, this module". Its own module tree gets that list in two steps: the status
/// view is opened, which the session remembers (`taskBrowseType` / `bugBrowseType`), then the `bymodule` view, which
/// lists the module's tickets (and those of the modules inside it) in the status the session remembers. The module
/// cookie the web pages also set is not read by the `.json` views (tried on 21.6), so the two steps it is.
///
/// The status lives in the session, so no other list of the same kind may be read on it between the two requests:
/// `ZenTaoListGate` lets the plain views run together and a module view run alone.
actor ZenTaoListGate {
    private var plain = 0
    private var alone = false
    private var waiting: [CheckedContinuation<Void, Never>] = []
    /// The status a module view left the session on; nil once a plain view may have moved it.
    private var status: String?
    /// Whether this ZenTao's report could not be used to count by module (`classicTaskModuleCounts`): not asked again.
    private(set) var reportRefused = false
    func refuseReport() { reportRefused = true }
    /// Whether the report has counted a view already: the first time is worth a line in the log.
    private var reportUsed = false
    func firstReportUsed() -> Bool {
        defer { reportUsed = true }
        return !reportUsed
    }

    func enterPlain() async {
        while alone { await wait() }
        plain += 1
        status = nil
    }

    func leavePlain() {
        plain -= 1
        status = nil
        wake()
    }

    /// Returns the status the session is known to be on, so a page of the same view need not set it again.
    func enterAlone() async -> String? {
        while alone || plain > 0 { await wait() }
        alone = true
        return status
    }

    func leaveAlone(status: String?) {
        alone = false
        self.status = status
        wake()
    }

    private func wait() async { await withCheckedContinuation { waiting.append($0) } }
    private func wake() {
        let all = waiting
        waiting = []
        all.forEach { $0.resume() }
    }
}

extension ZenTaoClient {
    /// A module id fit for a list address: digits, and not 0 (which ZenTao reads as every module).
    static func moduleParam(_ module: String?) -> String? {
        guard let module, !module.isEmpty, module.allSatisfy(\.isNumber), Int(module) != 0 else { return nil }
        return module
    }

    /// The raw statuses each task status view holds. A task whose story changed reads `changed` in any of them.
    static let taskViewStatuses: [String: Set<String>] = [
        "wait": ["wait", "changed"], "doing": ["doing", "changed"], "pause": ["pause", "changed"],
        "done": ["done", "changed"], "closed": ["closed", "changed"], "cancel": ["cancel", "changed"],
    ]
    /// The raw statuses of the bug views that hold one status only (the others mix them).
    static let bugViewStatuses: [String: Set<String>] = ["unconfirmed": ["active"], "unresolved": ["active"], "toclosed": ["resolved"]]

    /// Whether a page's tickets are in the statuses `wanted` (nil: a view that mixes statuses, nothing to check).
    static func viewFits(_ tickets: [JSON], _ wanted: Set<String>?) -> Bool {
        guard let wanted else { return true }
        return tickets.allSatisfy { ($0["status"] as? String).map { wanted.contains($0.lowercased()) } ?? true }
    }

    /// A plain view: any number of them read together, none while a module view is being read.
    func readPlainView<R>(_ gate: ZenTaoListGate, _ read: () async throws -> R) async throws -> R {
        await gate.enterPlain()
        do {
            let out = try await read()
            await gate.leavePlain()
            return out
        } catch {
            await gate.leavePlain()
            throw error
        }
    }

    /// Page `page` of status view `status` narrowed to `module`: the status view sets the session (one record is
    /// enough, and not at all when the last module view left it there), then the `bymodule` view is the page.
    /// `fits` checks the page is in that status: if something outside this client moved the session meanwhile, the
    /// two steps run once more, and a page that still does not fit is an error rather than another view's tickets.
    func readModuleView<R>(_ gate: ZenTaoListGate, status: String, module: String, page: (size: Int, id: Int),
                           read: (_ view: String, _ param: String, _ size: Int, _ page: Int) async throws -> R,
                           fits: (R) -> Bool) async throws -> R {
        var left = await gate.enterAlone()
        do {
            for _ in 0..<2 {
                if left != status { _ = try await read(status, "0", 1, 1) }
                let out = try await read("bymodule", module, page.size, page.id)
                if fits(out) {
                    await gate.leaveAlone(status: status)
                    return out
                }
                left = nil
            }
            throw ZenTaoError.http(status: nil, message: "ZenTao answered another view than the module's", hasResponse: false)
        } catch {
            await gate.leaveAlone(status: nil)
            throw error
        }
    }

    // MARK: Counts by module

    /// The cookie naming the tab of ZenTao's site a request is made from. ZenTao keeps what a list was narrowed to
    /// (`taskQueryCondition`) once per tab, and reads it back by the tab the request names: "my" when it names none,
    /// whatever page it asks for. Without it the report counted the list last read under "my" - what is assigned to
    /// the user - instead of the execution's view (seen on 21.6: 136 tasks counted for a view of 14).
    static let executionTab = "tab=execution"

    /// The most tasks a view may hold for its modules to be counted from the view itself, read whole in one request.
    static let countFromListUpTo = 200

    /// How many tasks each module of execution `executionId` holds in status view `browseType`, counted by ZenTao:
    /// module id -> tasks (`"0"`: tasks in no module). One short list request and one report, whatever the number
    /// of modules or tasks.
    ///
    /// ZenTao's task report ("tasks per module") counts the tasks of the list the session last read in the request's
    /// tab, so the status view is opened first (one record) and the report is asked next in the same tab, alone on
    /// the session like a module view. The counts are taken only if they add up to the view's own total: otherwise
    /// the report was about another list.
    func classicTaskModuleCounts(_ executionId: String, browseType: String, cancel: CancelSignal? = nil) async throws -> [String: Int] {
        _ = await taskListGate.enterAlone()
        do {
            let token = try await ensureToken()
            let list = try url("\(baseUrl)/execution-task-\(executionId)-\(browseType)-0-id_desc-0-1-1.json", query: [("zentaosid", token)])
            let inTab = ["Cookie": "zentaosid=\(token); \(Self.executionTab)"]
            let view = classicView(try await run(cancel: cancel) { [self] in try await perform(ZenTaoRequest(url: list, headers: inTab)) })
            guard let total = asMap(view?["pager"]).flatMap({ zentaoInt($0["recTotal"]) }) else {
                throw ZenTaoError.http(status: nil, message: "ZenTao task view reply had no total", hasResponse: false)
            }
            var form = ZenTaoForm()
            form.put("charts[]", list: ["tasksPerModule"])
            let report = try await run(cancel: cancel) { [self] in
                try await classicPost("task-report-\(executionId)-\(browseType)-default", .form(form), timeout: 30, cookies: Self.executionTab)
            }
            let counts = Self.moduleCounts(classicView(report), chart: "tasksPerModule")
            await taskListGate.leaveAlone(status: browseType)
            guard let counts else {
                let keys = (classicView(report) ?? asMap(report.data) ?? [:]).keys.sorted().prefix(12).joined(separator: ",")
                throw ZenTaoReportRefused(why: "no report in the reply (HTTP \(report.status), keys: \(keys))")
            }
            guard Self.countsFit(counts, total: total) else {
                throw ZenTaoReportRefused(why: "it counted \(counts.values.reduce(0, +)) tasks in \(counts.count) modules, the \(browseType) view has \(total)")
            }
            return counts
        } catch {
            await taskListGate.leaveAlone(status: nil)
            throw error
        }
    }

    /// How many tasks each module holds in status view `browseType`, for a ZenTao whose report cannot be used: module
    /// id -> its own tasks (`"0"`: no module).
    ///
    /// A view of up to `countFromListUpTo` tasks is read whole and counted here: two requests, whatever the modules
    /// (each request is about half a second on a slow server, and one session answers them one at a time). A larger
    /// view is asked module by module (`classicTaskModuleTotals`).
    func classicTaskModuleOwnCounts(_ executionId: String, browseType: String, modules: [ZenTaoModuleLink],
                                    cancel: CancelSignal? = nil) async throws -> [String: Int] {
        let whole = try await classicExecutionTasks(executionId, browseType: browseType, recPerPage: 1, pageID: 1, cancel: cancel).total
        guard whole > 0 else { return [:] }
        if whole <= Self.countFromListUpTo {
            let all = try await classicExecutionTasks(executionId, browseType: browseType, recPerPage: Self.countFromListUpTo, pageID: 1, cancel: cancel)
            if let counts = Self.ownModuleCounts(all, status: browseType) { return counts }
        }
        let totals = try await classicTaskModuleTotals(executionId, browseType: browseType, whole: whole, modules: modules, cancel: cancel)
        return OwnZenTaoModuleCounts()(totals: totals, modules: modules, whole: whole)
    }

    /// A view's tasks counted by module (`"0"`: none), when `view` is the whole of it: every task the pager counts is
    /// there once, in the view's own status. Nil otherwise - a page of a longer view, or rows the view does not count
    /// (a parent listed for its subtask) - so a count is never made of part of a view.
    static func ownModuleCounts(_ view: ZenTaoExecutionTasksResponse, status: String) -> [String: Int]? {
        let wanted = taskViewStatuses[status]
        var seen = Set<String>()
        var out: [String: Int] = [:]
        for task in view.tasks where !task.idString.isEmpty && seen.insert(task.idString).inserted {
            if let wanted, let raw = task.status as? String, !wanted.contains(raw.lowercased()) { return nil }
            out["\(zentaoInt(task.module) ?? 0)", default: 0] += 1
        }
        return seen.count == view.total ? out : nil
    }

    /// The tasks of each module of `modules` in status view `browseType`, as ZenTao counts a module: with the modules
    /// inside it. `whole` is the view's total.
    ///
    /// One short request a module (`bymodule`, one record: the total is in the pager), fewer where it can be known
    /// without asking: nothing is inside a module with no task, and once a folder's tasks are all accounted for the
    /// modules after it hold none.
    func classicTaskModuleTotals(_ executionId: String, browseType: String, whole: Int, modules: [ZenTaoModuleLink],
                                 cancel: CancelSignal? = nil) async throws -> [String: Int] {
        var inside: [String: [String]] = [:]
        for m in modules where Self.moduleParam(m.id) != nil { inside[m.parent ?? "", default: []].append(m.id) }
        var totals: [String: Int] = [:]
        var folders: [(id: String, tasks: Int)] = [("", whole)]
        while !folders.isEmpty {
            let folder = folders.removeFirst()
            var left = folder.tasks
            for id in inside[folder.id] ?? [] where left > 0 {
                let n = try await classicExecutionTasks(executionId, browseType: browseType, module: id, recPerPage: 1, pageID: 1, cancel: cancel).total
                totals[id] = n
                left -= n
                if n > 0, inside[id] != nil { folders.append((id, n)) }
            }
        }
        return totals
    }

    /// A report page's `datas[chart]` as key -> count; nil when the reply holds no report. No tickets at all comes as
    /// an empty list, which is a report of nothing.
    static func moduleCounts(_ view: JSON?, chart: String) -> [String: Int]? {
        guard let view, let datas = view["datas"] else { return nil }
        guard let rows = asMap(datas).flatMap({ $0[chart] }) else { return (datas as? [Any])?.isEmpty == true ? [:] : nil }
        if let empty = rows as? [Any], empty.isEmpty { return [:] }
        guard let byKey = asMap(rows) else { return nil }
        var out: [String: Int] = [:]
        for (key, row) in byKey {
            guard let count = asMap(row).flatMap({ zentaoInt($0["value"]) }) else { return nil }
            out[key] = count
        }
        return out
    }

    /// Whether `counts` add up to the list's `total`, give or take a ticket made or closed between the two requests.
    static func countsFit(_ counts: [String: Int], total: Int) -> Bool {
        abs(counts.values.reduce(0, +) - total) <= max(2, total / 50)
    }
}

/// ZenTao's report cannot count this client's tasks by module: no right to see it, or it counts another list.
struct ZenTaoReportRefused: Error { var why: String }
