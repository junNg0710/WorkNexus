/// Not in the Flutter app (its boards were read again only on demand).
import AppKit
import CoreDomain
import CoreUI
import SwiftUI

/// Keeps the Tasks or the Bugs board current: new and changed tickets are picked up when the reader comes back to the
/// board (from another place of the app, or to the app itself), when they click the rail button of the place they are
/// already on, and every few minutes while the board is on screen. Nothing is read while the Mac has no network, nor,
/// by the timer, while the window is hidden.
///
/// When the board was last read is kept by the state (`ZentaoUIState.refreshBoardIfDue`), not here: the section's view
/// may be built anew on a return, and a time kept in it would start over with it.
struct ZentaoAutoRefresh: ViewModifier {
    let state: ZentaoUIState
    let bugs: Bool
    /// The reader's own login: on a team's board their work is read before the others'.
    let login: String
    @KeptAwake private var sectionActive
    /// How often a board on screen is read again. Not shorter: a team's round takes this ZenTao some 20 s.
    static let interval: Duration = .seconds(120)
    /// Coming back to the app reads again only when the last read is at least this old (switching apps often).
    static let resumeGap: TimeInterval = 30
    /// Coming back to the board, or clicking its rail button again: the timer's turn passes too when a read was just
    /// made.
    static let returnGap = ZentaoUIState.returnGap

    func body(content: Content) -> some View {
        content
            .task(id: sectionActive) {
                guard sectionActive else { return }
                // Back on the board: kept behind another place, it shows what it held when it was left.
                read(after: Self.returnGap)
                while !Task.isCancelled {
                    try? await Task.sleep(for: Self.interval)
                    if Task.isCancelled { return }
                    // Not on top of a read just made (the Refresh button, a click on the rail button).
                    if AppVisibility.isOnScreen { read(after: Self.returnGap) }
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                if sectionActive { read(after: Self.resumeGap) }
            }
            .onChange(of: state.deps.nav.currentPlaceTaps) { if sectionActive { read(after: Self.returnGap) } }
    }

    private func read(after gap: TimeInterval) { state.readAgainIfDue(bugs: bugs, after: gap, first: login) }
}

extension View {
    func zentaoAutoRefresh(_ state: ZentaoUIState, bugs: Bool, login: String) -> some View {
        modifier(ZentaoAutoRefresh(state: state, bugs: bugs, login: login))
    }
}
