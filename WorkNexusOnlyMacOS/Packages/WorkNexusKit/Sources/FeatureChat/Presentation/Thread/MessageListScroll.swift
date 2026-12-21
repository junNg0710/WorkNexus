/// Ported from: lib/features/chat/presentation/widgets/message_list_view.dart + message_list.dart (_onScrollMetrics)
import CoreDomain
import CoreUI
import SwiftUI

/// What the list reports about where it is scrolled.
struct ThreadScrollMetrics: Equatable {
    var nearTop = false
    var nearBottom = false
    /// Far enough from the newest message to show the jump-to-latest button.
    var away = false
    /// At the very end of the list: nothing is left below.
    var atEnd = false
    /// Changes as rows are added, so a first page too short to fill the screen still asks for the next one.
    var contentHeight = 0
    /// The room the list has: less when the input grows.
    var containerHeight = 0

    /// How close (in points) to either end of the loaded messages the user may scroll before the next page is fetched,
    /// so it is usually there in time: a page from the server takes about a second, and at 600 the reader scrolling up
    /// reached the top and waited on the spinner.
    static let loadThreshold: CGFloat = 1500
    /// Distance from the newest message that shows the jump-to-latest button.
    static let awayThreshold: CGFloat = 400

    init() {}
    init(offset: CGFloat, content: CGFloat, container: CGFloat) {
        let below = max(0, content - container - offset)
        nearTop = offset < Self.loadThreshold
        nearBottom = below < Self.loadThreshold
        away = below > Self.awayThreshold
        atEnd = below < 1
        contentHeight = Int(content)
        containerHeight = Int(container)
    }
}

/// One row of the list: the line above the oldest message, or a row of the chat.
private enum ThreadListEntry: Identifiable {
    case header
    case row(ChatListRow)

    var id: String {
        switch self {
        case .header: "#header"
        case .row(let row): row.id
        }
    }
}

/// The list of rows, oldest first, held at its end (`BottomRowList`): new messages keep the newest one in view and older
/// pages added above leave the reader where they were. AppKit scrolls it, off the main thread.
struct MessageListScroll: View {
    @Environment(\.appTheme) private var theme
    let ctx: ThreadContext
    let showSenders: Bool
    /// While the chat opens, only the newest rows are built at first (see `ChatOpeningStage`).
    var stage = ChatOpeningStage.all
    /// Says to the log when the list has messages and shows none, and asks for it to be built again (`rebuild`), as build
    /// `build` of this chat's list.
    let emptyLog: ChatEmptyListLog
    let build: Int
    let rebuild: () -> Void
    /// Sends the list to a message, or to its end.
    @State private var list = BottomRowController()
    /// Where the list is scrolled. Like `visible`, read only by the load checks, never drawn: as state it redrew the list
    /// whenever the content height changed, which it does as rows scroll in and get measured.
    @State private var scrolled = ScrollMemo()
    /// Whether the list is scrolling, for the rows to read when the pointer comes over them (never drawn).
    @State private var activity = ChatScrollActivity()
    /// The rows (at least partly) on screen. Kept outside SwiftUI's state: it changes as every row scrolls in or out, and as
    /// state it re-ran this view - and every row of the list - on each change, which made scrolling stutter.
    @State private var visible = VisibleRows()
    /// The first page has been in for a moment (or the list was sent to a message): from then on reaching the top asks
    /// for older messages. Before, the top is just where a list not yet filled starts.
    @State private var positioned = false
    /// The first page was all in, at the newest message (once).
    @State private var opened = false
    /// How many prepends the list has taken in; loads wait for the rest.
    @State private var handledPrepends = 0
    /// Position changes made by a scroll request settle first; loads wait until then.
    @State private var quietUntil = Date.distantPast

    /// Stands for the room under the newest message among the rows on screen.
    private static let bottomId = "#bottom"

    var body: some View {
        let model = ctx.model
        // The room under the newest message is part of the content, so the list's end shows the message whole.
        BottomRowList(entries, controller: list, events: events, topInset: theme.spacing.s16, bottomInset: theme.spacing.s16) { entry in
            switch entry {
            case .header:
                MessageListHeaderView(reachedStart: model.reachedStart, isEmpty: model.rows.isEmpty, failed: model.loadFailed) {
                    requestOlder()
                }
            case .row(let row):
                // The messages span the chat's frame at any width, in line with the header and the composer: other
                // people's against its leading edge, your own against its trailing edge (bubbles keep their own cap).
                ThreadRowView(ctx: ctx, row: row, showSenders: showSenders).equatable()
            }
        }
        // A right-click on text anywhere in the list gets the app's menu, even on a message the pointer was not seen over.
        .background { MessageListRightClick() }
        .environment(\.chatScrollActivity, activity)
        .keptAwake(while: activity.motion)
        .onChange(of: model.loadingOlder) { _, _ in loadIfNeeded() }
        .onChange(of: model.loadingNewer) { _, _ in loadIfNeeded() }
        // The first page comes in at the bottom; only a moment later does the top ask for more.
        .onChange(of: model.loaded, initial: true) { _, loaded in
            guard loaded, !positioned else { return }
            quietUntil = Date().addingTimeInterval(0.5)
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(550))
                positioned = true
                loadIfNeeded()
            }
        }
        // Every row of the first page is in. The list is at its newest message by itself: it is counted from its end.
        .onChange(of: stage == .all && model.loaded, initial: true) { _, ready in
            guard ready, !opened else { return }
            opened = true
            noteIfBlank(after: "opened")
        }
        // Older rows were added above. The reader's rows stay where they are; no new page is asked for until the list
        // has said where it is now, with those rows in it.
        .onChange(of: model.prependCount) { _, _ in
            Task { @MainActor in
                try? await Task.sleep(for: Self.prependSettle)
                handledPrepends = model.prependCount
                loadIfNeeded()
            }
        }
        .onDisappear { PerformanceLog.setContext("chat", nil) }
        // A chat kept open behind another one comes back at its newest message, as one just opened does.
        .onChange(of: ctx.state.isOnScreen) { _, shown in
            if shown { showLatest(); noteIfBlank(after: "back on screen") } else { settleAtLatestWhileHidden() }
        }
        // `initial`: a request made before the rows came in (a jump while the chat was opening) is taken when they do.
        .onChange(of: model.scrollRequest, initial: true) { _, request in
            guard let request else { return }
            scroll(request)
        }
    }

    private var entries: [ThreadListEntry] {
        (stage == .all ? [.header] : []) + stage.shown(ctx.model.rows).map { .row($0) }
    }

    private var events: BottomRowEvents {
        var events = BottomRowEvents()
        events.showing = { rows, end in showing(rows, end: end) }
        events.geometry = { moved($0) }
        events.scrolling = { on in
            activity.scrolling(on)
            if !on { checkLatestButton(after: "a scroll") }
        }
        events.hand = { activity.userScrolls += 1 }
        return events
    }

    private func showing(_ rows: Set<AnyHashable>, end: Bool) {
        var ids = Set(rows.compactMap { $0.base as? String })
        if end { ids.insert(Self.bottomId) }
        visible.ids = ids
        ctx.model.autoTranslation?.showing(ids)
        if ids.isEmpty { noteIfBlank(after: ChatEmptyListLog.rowsLeft) }
        if PerformanceLog.isEnabled { PerformanceLog.setContext("chat", ChatRowsOnScreen.describe(ctx.model.rows, visible: ids)) }
    }

    private func moved(_ geometry: BottomRowGeometry) {
        let model = ctx.model
        let new = ThreadScrollMetrics(offset: geometry.offset, content: geometry.content, container: geometry.container)
        guard new != scrolled.metrics else { return }
        scrolled.metrics = new
        if model.away != new.away { model.away = new.away }
        loadIfNeeded()
    }

    private func requestOlder() {
        guard !ctx.model.loadingOlder else { return }
        ctx.model.beginLoadOlder()
    }

    /// Fetches the next older page near the top — and, in a window jumped to far back, the next newer one near the bottom.
    private func loadIfNeeded() {
        let model = ctx.model
        guard positioned, Date() >= quietUntil, handledPrepends == model.prependCount else { return }
        if scrolled.metrics.nearTop, model.canAutoLoadOlder { requestOlder() }
        if scrolled.metrics.nearBottom, model.canAutoLoadNewer { model.beginLoadNewer() }
    }

    /// How long after older rows came in the list is given to say where it is, before the next page may be asked for.
    private static let prependSettle = Duration.milliseconds(120)

    private func scroll(_ request: ChatScrollRequest) {
        positioned = true
        quietUntil = Date().addingTimeInterval(0.8)
        let touches = activity.userScrolls
        Task { @MainActor in
            // After the rows of a new window are in the list.
            try? await Task.sleep(for: .milliseconds(40))
            // A jumped-to row is kept in place by the list while the rows around it are measured.
            let glide: TimeInterval? = request.animates(onScreen: visible.ids) ? theme.motion.slow : nil
            switch request.target {
            case .bottom: list.scrollToEnd(over: glide)
            case .message(let gid): list.scroll(to: gid, anchor: 0.5, over: glide)
            case .newSince: list.scroll(to: ChatListItem.newSince.id, anchor: ChatNewSinceLine.scrollAnchor.y, over: glide)
            }
            try? await Task.sleep(for: .seconds(1 + (glide ?? 0)))
            if ctx.model.scrollRequest == request, activity.userScrolls == touches { checkLatestButton(after: "\(request.target)") }
        }
    }

    private func checkLatestButton(after what: String) {
        LatestButtonCheck.settle(ctx.model, metrics: scrolled.metrics, endInView: visible.ids.contains(Self.bottomId), after: what)
    }

    /// Back on screen: at the newest message. At once (not in a task), so a jump asked for in the same update comes after
    /// it and wins.
    private func showLatest() { ctx.model.returnToLatest(atEnd: scrolled.metrics.atEnd) }

    /// Behind another chat the list goes to its newest message ahead of time, so coming back shows it there from the first
    /// frame. A moment after it left, not in the frames of the switch itself.
    private func settleAtLatestWhileHidden() {
        Task { @MainActor in
            try? await Task.sleep(for: Self.hiddenSettle)
            if !ctx.state.isOnScreen { showLatest() }
        }
    }

    private static let hiddenSettle = Duration.milliseconds(400)

    /// A moment after `event`: on screen with messages and none of them showing, the list says what it knows to the log
    /// and may be built again.
    private func noteIfBlank(after event: String) {
        Task { @MainActor in
            try? await Task.sleep(for: ChatEmptyListLog.patience)
            let model = ctx.model
            let reading = ChatEmptyListLog.Reading(
                chat: ctx.state.chatGid, after: event, rows: model.rows.count, visible: visible.ids.count,
                onScreen: ctx.state.isOnScreen, stage: "\(stage)", loaded: model.loaded, around: model.window.isAround,
                metrics: scrolled.metrics, held: scrolled.metrics.atEnd, positioned: positioned, opened: opened,
                scrolling: activity.isScrolling)
            if emptyLog.note(reading, build: build) { rebuild() }
        }
    }
}
