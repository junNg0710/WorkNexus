/// Not in the Flutter app (its boards were read again only on demand).
import AppKit
import CoreDomain
import CoreUI
import SwiftUI

/// Keeps the Tasks and Bugs boards current while they are looked at: new and changed tickets are picked up when the app
/// comes back to the front and every few minutes while a board is on screen. Nothing is read while the window is hidden
/// or the Mac has no network.
struct ZentaoAutoRefresh: ViewModifier {
    let state: ZentaoUIState
    @KeptAwake private var sectionActive
    /// How often a board on screen is read again. Not shorter: a team's round takes this ZenTao some 20 s.
    static let interval: Duration = .seconds(120)
    /// Coming back to the app reads again only when the last read is at least this old (switching apps often).
    static let resumeGap: TimeInterval = 30
    @State private var lastRun = Date()
    /// A read is under way: a team's can outlast the gap between the timer and a return to the app.
    @State private var running = false

    func body(content: Content) -> some View {
        content
            .task(id: sectionActive) {
                guard sectionActive else { return }
                while !Task.isCancelled {
                    try? await Task.sleep(for: Self.interval)
                    if Task.isCancelled { return }
                    if AppVisibility.isOnScreen, Connectivity.isOnline { await run() }
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                guard sectionActive, Connectivity.isOnline, Date().timeIntervalSince(lastRun) >= Self.resumeGap else { return }
                Task { await run() }
            }
    }

    private func run() async {
        guard !running else { return }
        running = true
        defer { running = false }
        lastRun = Date()
        await state.refreshShownBoards()
    }
}

extension View {
    func zentaoAutoRefresh(_ state: ZentaoUIState) -> some View { modifier(ZentaoAutoRefresh(state: state)) }
}
