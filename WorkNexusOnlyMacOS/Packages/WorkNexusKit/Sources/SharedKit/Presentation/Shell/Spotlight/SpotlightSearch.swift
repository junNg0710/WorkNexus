/// Not in the Flutter app.
import CoreUI
import SwiftUI

/// The app's one search, as Spotlight: ⌘K (or a click on the title bar's search) brings a field a fifth of the way down
/// the window over a dimmed page, the results under it (`WorkspaceSearch`: bugs, tasks, chats, people, messages). ↑ / ↓ + Return or
/// a click open one, Tab steps through the tabs, Esc or a click outside closes it. Clicked open with nothing typed, it
/// offers the last searches and the chats last active. Opened again, it holds what was typed last time, selected, so
/// typing replaces it and ↑ / ↓ or Return go on with it.
struct SpotlightSearch: View {
    @Environment(\.appTheme) private var theme
    let model: ShellModel
    @State private var search: PlaceSearch?
    @State private var text = ""
    @State private var hits: [PlaceSearchHit] = []
    @State private var highlight = -1
    @State private var searching = false
    /// The servers are being asked for the same search (`PlaceSearch.reach`); none of them answered the last one.
    @State private var reaching = false
    @State private var unreached = false
    @State private var task: Task<Void, Never>?
    /// Every match was asked for ("Show all"), until the text changes.
    @State private var all = false
    /// The tab picked ("" until one is: "All"), and the choice made in each of its menus.
    @State private var scope = ""
    @State private var chosen: [String: String] = [:]
    @FocusState private var focused: Bool

    private var scopeId: String? { scope.isEmpty ? search?.scopes.first?.id : scope }
    /// A tab other than "All" narrows the search, which then has something to list with nothing typed.
    private var narrowed: Bool { scopeId != search?.scopes.first?.id }
    private var typed: String { text.trimmingCharacters(in: .whitespaces) }

    var body: some View {
        ZStack(alignment: .top) {
            theme.colors.scrim.opacity(0.18).ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { close() }
            GeometryReader { window in
                VStack(spacing: theme.spacing.s8) {
                    SpotlightField(text: $text, placeholder: search?.placeholder ?? "", focused: $focused, selectsText: !model.spotlightQuery.isEmpty,
                                   onSubmit: { if hits.indices.contains(highlight) { pick(hits[highlight]) } },
                                   onMove: move, onTab: nextScope, onClear: { text = "" })
                    if let search {
                        PlaceSearchResults(place: search, hits: hits, highlight: highlight, searching: searching, reaching: reaching, unreached: unreached,
                                           offering: typed.isEmpty && !narrowed,
                                           scope: Binding(get: { scopeId ?? "" }, set: { scope = $0; focused = true }),
                                           chosen: Binding(get: { chosen }, set: { chosen = $0; focused = true }), onSelect: pick, onExtra: extra)
                    }
                }
                .frame(width: theme.sizes.dialogLg)
                .padding(.top, fieldTop(window.size.height))
                .frame(maxWidth: .infinity)
            }
        }
        .onAppear {
            search = WorkspaceSearch.make(model: model, chat: model.host.chatSearch())
            text = model.spotlightQuery
            #if DEBUG
            if let demo = ProcessInfo.processInfo.environment["WN_DEMO_SPOTLIGHT"] { text = demo }
            #endif
            run()
        }
        .onDisappear { task?.cancel(); model.spotlightQuery = text }
        .onChange(of: text) { _, _ in all = false; run() }
        .onChange(of: scope) { _, _ in all = false; run() }
        .onChange(of: chosen) { _, _ in all = false; run() }
        .onChange(of: model.nav.rail) { _, _ in close() }
        .onChange(of: model.nav.openTicketId) { _, id in if id != nil { close() } }
    }

    /// Where the field sits, as Spotlight's: a fifth of the way down the window, and still there as the results
    /// under it grow and shrink. Higher in a short window, so the panel at its tallest stays inside it.
    private func fieldTop(_ height: CGFloat) -> CGFloat {
        let lowest = height - Self.tallestPanel - theme.spacing.s24
        return max(theme.sizes.titleBar + theme.spacing.s16, min(height * Self.fieldHeight, lowest))
    }

    /// The field's top down the window, as a share of its height: where Spotlight's bar starts on a screen the window
    /// fills (measured side by side, 2026-12-03; 0.3 sat clearly lower).
    private static let fieldHeight: CGFloat = 0.2
    /// The field, the tabs, the list at its tallest and the note under it.
    private static let tallestPanel: CGFloat = 580

    /// Searches what is typed (a moment after the last key, so not on every letter); with nothing typed on "All", lists
    /// what is offered instead.
    private func run() {
        guard let search else { return }
        task?.cancel()
        reaching = false; unreached = false
        if typed.isEmpty, !narrowed {
            task = Task { @MainActor in
                let offered = await search.suggestions()
                guard !Task.isCancelled, typed.isEmpty, !narrowed else { return }
                hits = offered; highlight = -1; searching = false
            }
            return
        }
        searching = true
        let request = PlaceSearchRequest(query: typed, all: all, scope: scopeId, options: chosen)
        task = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(150))
            guard !Task.isCancelled else { return }
            let found = await search.search(request)
            guard !Task.isCancelled else { return }
            hits = found; highlight = request.query.isEmpty ? -1 : 0; searching = false
            await reach(search, request)
        }
    }

    /// Looks further than this Mac for `request`, now that its results are listed: after a pause, so that words still
    /// being typed do not each go to a server. What is found is listed by searching again; the row highlighted stays so.
    private func reach(_ search: PlaceSearch, _ request: PlaceSearchRequest) async {
        guard let reach = search.reach, !request.query.isEmpty else { return }
        try? await Task.sleep(for: .milliseconds(300))
        guard !Task.isCancelled else { return }
        reaching = true
        let outcome = await reach(request)
        guard !Task.isCancelled else { return }
        reaching = false; unreached = outcome == .failed
        guard outcome == .found else { return }
        let again = await search.search(request)
        guard !Task.isCancelled else { return }
        let held = hits.indices.contains(highlight) ? hits[highlight].id : nil
        hits = again
        highlight = held.flatMap { id in again.firstIndex { $0.id == id } } ?? (again.isEmpty ? -1 : 0)
    }

    private func move(_ d: Int) -> KeyPress.Result {
        guard !hits.isEmpty else { return .ignored }
        highlight = highlight < 0 ? (d > 0 ? 0 : hits.count - 1) : (highlight + d + hits.count) % hits.count
        return .handled
    }

    /// Tab steps through the tabs.
    private func nextScope() -> KeyPress.Result {
        guard let scopes = search?.scopes, scopes.count > 1, let at = scopes.firstIndex(where: { $0.id == scopeId }) else { return .ignored }
        scope = scopes[(at + 1) % scopes.count].id
        return .handled
    }

    private func pick(_ hit: PlaceSearchHit) {
        switch hit.action {
        case .open(let go):
            if !typed.isEmpty { search?.remember(typed) }
            close()
            go()
        case .fill(let query): text = query; focused = true
        case .showAll: all = true; focused = true; run()
        case .narrow(let kind): scope = kind; focused = true
        }
    }

    /// The small button at the end of a result: what it does closes the search, as opening the result does.
    private func extra(_ hit: PlaceSearchHit) {
        if !typed.isEmpty { search?.remember(typed) }
        close()
        hit.extra?.run()
    }

    private func close() { task?.cancel(); model.spotlightOpen = false }
}

/// The search's field: a large one, as Spotlight's, with ⎋ to say how it closes.
private struct SpotlightField: View {
    @Environment(\.appTheme) private var theme
    @Binding var text: String
    let placeholder: String
    var focused: FocusState<Bool>.Binding
    let selectsText: Bool
    let onSubmit: () -> Void
    let onMove: (Int) -> KeyPress.Result
    let onTab: () -> KeyPress.Result
    let onClear: () -> Void

    var body: some View {
        let c = theme.colors
        AppPopupCard {
            HStack(spacing: theme.spacing.s10) {
                Image(systemName: "magnifyingglass").font(theme.typography.title).foregroundStyle(c.tx3)
                TextField(placeholder, text: $text)
                    .textFieldStyle(.plain).font(theme.typography.title).focused(focused)
                    .onSubmit(onSubmit)
                    .onKeyPress(.downArrow) { onMove(1) }
                    .onKeyPress(.upArrow) { onMove(-1) }
                    .onKeyPress(.tab) { onTab() }
                if text.isEmpty {
                    Text(verbatim: "esc").font(theme.typography.caption).foregroundStyle(c.tx3)
                } else {
                    AppSmallButton(action: onClear) { Image(systemName: "xmark.circle.fill").foregroundStyle(c.tx3) }
                }
            }
            .padding(.horizontal, theme.spacing.s16).padding(.vertical, theme.spacing.s12)
            .background(SpotlightKeyboard(selectsText: selectsText))
            .background(c.panel.opacity(0.88))
        }
        // The field asks for the keyboard itself, once it is there: the search builds it only when the window's size is
        // known, after the search's own `onAppear`, and a focus asked for before then went to the page's own field.
        .onAppear { focused.wrappedValue = true }
        // While the search is open the keyboard is its field's: something of the page behind that takes it (a chat's
        // input did, as it was built) gives it back.
        .onChange(of: focused.wrappedValue) { _, on in
            if !on { Task { @MainActor in focused.wrappedValue = true } }
        }
    }
}
