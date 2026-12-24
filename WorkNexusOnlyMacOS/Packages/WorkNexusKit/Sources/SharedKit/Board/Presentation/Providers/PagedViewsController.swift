import CoreDomain
import Foundation
import Observation

/// Ported from: lib/shared/board/presentation/paged_views_controller.dart
/// What a paged board (ZenTao bug views / task statuses) has loaded of each server view. A tool creates one with its
/// `fetchPage` and calls `open(...)` when the board opens or the scope changes; columns call `loadMore`.
@MainActor @Observable
public final class PagedViewsController<V: Hashable & Sendable> {
    public typealias PageFetcher = @Sendable (_ view: V, _ page: Int, _ limit: Int, _ cancel: CancelSignal) async -> Outcome<ViewPage>

    public private(set) var views: [V: PagedViewState] = [:]
    private let fetchPage: PageFetcher
    private let isFiltered: @MainActor () -> Bool
    private var generation = 0
    private var cancel = CancelSignal()

    /// - Parameters:
    ///   - isFiltered: whether the board's filter can hide tickets (`FilterState.narrowsTickets`): a filtered board scans several pages per load.
    public init(isFiltered: @escaping @MainActor () -> Bool, fetchPage: @escaping PageFetcher) {
        self.isFiltered = isFiltered; self.fetchPage = fetchPage
    }

    /// What each view has loaded (feeds `ScopePagedViewTickets`).
    public var loads: PagedViewLoads<V> { PagedViewLoads.of(views) }

    /// Resets to fresh views (`finished` for views known to be empty) and starts loading the `opening` ones.
    public func open(views list: [V], opening: [V] = [], finished: Bool = false) {
        generation += 1
        cancel.cancel()
        cancel = CancelSignal()
        views = Dictionary(list.map { ($0, PagedViewState(hasMore: !finished)) }, uniquingKeysWith: { a, _ in a })
        for v in opening { Task { await loadMore(v) } }
    }

    /// Loads the next page(s) of `view`; `visible` is how many of its cards the column shows now (filtered scans).
    public func loadMore(_ view: V, visible: Int? = nil) async {
        guard let current = views[view],
              let plan = PlanViewLoad()(ViewLoadRequest(state: current, filtered: isFiltered(), visible: visible)) else { return }
        let gen = generation, cancel = self.cancel, fetch = fetchPage
        views[view] = plan.loading
        let pages = await withTaskGroup(of: (Int, Outcome<ViewPage>).self) { group in
            for page in plan.pages {
                group.addTask { (page, await fetch(view, page, kPagedViewPageSize, cancel)) }
            }
            var out: [(Int, Outcome<ViewPage>)] = []
            for await r in group { out.append(r) }
            return out.sorted { $0.0 < $1.0 }.map(\.1)
        }
        if cancel.isCancelled || gen != generation { return }
        views[view] = ApplyViewPages()(ViewPagesResult(state: views[view] ?? plan.loading, pages: pages))
    }

    /// Reads every view that has loaded again, keeping the pages already loaded: the board picks up what changed
    /// elsewhere without losing its place. The first page is read; when it shows that the view changed past it
    /// (`ViewChangedPastHead`), the loaded pages are read again as one, so a ticket that left the view leaves the board.
    /// A view that is loading or not started is left alone; a failed read changes nothing (the next one tries again).
    /// - Parameters:
    ///   - only: the views to read (nil: every one) - a view no column on screen draws on need not be asked.
    ///   - whole: asked for by hand: the loaded pages are read again whatever the first page says, and a view whose
    ///     last page failed is tried again.
    /// - Returns: false when ZenTao could not be read for one of the views.
    @discardableResult
    public func refreshHeads(only: Set<V>? = nil, whole: Bool = false) async -> Bool {
        let gen = generation, cancel = self.cancel, fetch = fetchPage
        var failed = false
        var retried = Set<V>()
        if whole {
            retried = Set(views.filter { (only?.contains($0.key) ?? true) && $0.value.failure != nil }.keys)
            for view in retried { await retry(view); failed = failed || views[view]?.failure != nil }
            if cancel.isCancelled || gen != generation { return true }
        }
        let ready = views.filter {
            (only?.contains($0.key) ?? true) && !retried.contains($0.key) && $0.value.started && !$0.value.loading && $0.value.failure == nil
        }
        let reads = await withTaskGroup(of: (V, Int, Outcome<ViewPage>).self) { group in
            for (view, state) in ready {
                // Depth 0: the first page alone.
                let depth = whole && state.page > 1 ? state.page : 0
                group.addTask { (view, depth, depth > 0 ? await Self.reread(view, pages: depth, fetch, cancel) : await fetch(view, 1, kPagedViewPageSize, cancel)) }
            }
            var out: [(V, Int, Outcome<ViewPage>)] = []
            for await r in group { out.append(r) }
            return out
        }
        if cancel.isCancelled || gen != generation { return true }
        for (view, depth, result) in reads {
            guard case .success(let read) = result else { failed = true; continue }
            guard let state = views[view], !state.loading else { continue }
            if depth > 0 {
                if state.page == depth { views[view] = ApplyViewReread()(state, read) }
            } else if ViewChangedPastHead()(state, read) {
                let pages = state.page
                let again = await Self.reread(view, pages: pages, fetch, cancel)
                if cancel.isCancelled || gen != generation { return true }
                guard let now = views[view], !now.loading else { continue }
                if case .success(let all) = again, now.page == pages { views[view] = ApplyViewReread()(now, all) }
                else { views[view] = ApplyViewHead()(now, read); failed = failed || again.value == nil }
            } else {
                views[view] = ApplyViewHead()(state, read)
            }
        }
        return !failed
    }

    /// The first `pages` pages of `view` read as one: a single request while they hold at most `kPagedViewRereadSize`
    /// tickets (this ZenTao answers one request at a time, so one large read beats ten small ones), else one after another.
    private static func reread(_ view: V, pages: Int, _ fetch: PageFetcher, _ cancel: CancelSignal) async -> Outcome<ViewPage> {
        let depth = pages * kPagedViewPageSize, size = min(depth, kPagedViewRereadSize)
        var tickets: [Ticket] = []
        var page = 1
        while true {
            switch await fetch(view, page, size, cancel) {
            case .failure(let f): return .failure(f)
            case .success(let v):
                tickets.append(contentsOf: v.tickets)
                if !v.hasMore || v.tickets.isEmpty || page * size >= depth { return .success(ViewPage(tickets: tickets, total: v.total, hasMore: v.hasMore)) }
            }
            page += 1
        }
    }

    /// Clears a failed page and tries again.
    public func retry(_ view: V) async {
        if var s = views[view] { s.failure = nil; views[view] = s }
        await loadMore(view)
    }
}
