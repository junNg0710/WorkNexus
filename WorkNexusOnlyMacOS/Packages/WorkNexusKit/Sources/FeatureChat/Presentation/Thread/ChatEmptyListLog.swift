/// Not in the Flutter app.
import AppKit
import CoreDomain
import CoreUI
import Foundation

/// A chat on screen that has messages and shows none of them. Seen once (30 Nov 2026): the header and the input were
/// there, the list was blank in every chat already built, and only a restart brought the messages back; it could not be
/// made to happen again. So when a list finds itself like that, what it knows about itself goes to the log, for the next
/// time to say why. A plain reference: kept by the list without redrawing it.
@MainActor
final class ChatEmptyListLog {
    /// How long a list may show nothing before it is noted: an opening chat has no row on screen for a few frames.
    static let patience: Duration = .seconds(1)
    /// Between two notes of one list.
    static let gap: TimeInterval = 30

    /// What a list knows about itself.
    struct Reading: Equatable {
        var chat: String
        /// What happened a moment before: "opened", "back on screen", "its rows left the screen".
        var after: String
        var rows: Int
        var visible: Int
        var onScreen: Bool
        var stage: String
        var loaded: Bool
        var around: Bool
        var metrics: ThreadScrollMetrics
        var held: Bool
        var positioned: Bool
        var opened: Bool
        var scrolling: Bool
    }

    private var last = Date.distantPast
    private let write: (String) -> Void
    private let window: () -> String

    init(write: @escaping (String) -> Void = { Diagnostics.info("chat", $0) }, window: @escaping () -> String = ChatEmptyListLog.windowNow) {
        self.write = write; self.window = window
    }

    /// Messages there are, the chat is the one on screen, and no row of it is.
    static func isBlank(_ r: Reading) -> Bool { r.onScreen && r.rows > 0 && r.visible == 0 }

    /// Writes `reading` when it is a blank list, at most once per `gap`.
    func note(_ reading: Reading, now: Date = Date()) {
        guard Self.isBlank(reading), now.timeIntervalSince(last) >= Self.gap else { return }
        last = now
        write(Self.line(reading, window: window()))
    }

    static func line(_ r: Reading, window: String) -> String {
        let m = r.metrics
        let flags = [("loaded", r.loaded), ("around a message", r.around), ("at its end", m.atEnd), ("near its top", m.nearTop),
                     ("away from the newest", m.away), ("held at the end", r.held), ("placed", r.positioned), ("opened", r.opened),
                     ("scrolling", r.scrolling)]
        let said = flags.map { $0.1 ? $0.0 : "not " + $0.0 }.joined(separator: ", ")
        return "No message on screen in chat \(r.chat.prefix(8)) a moment after \(r.after): \(r.rows) rows, stage \(r.stage), "
            + "list \(m.containerHeight) pt high holding \(m.contentHeight) pt; \(said); \(window)"
    }

    /// The app and its window, as far as they decide what is drawn.
    static func windowNow() -> String {
        let key = NSApp?.keyWindow != nil
        return "app \(NSApp?.isActive == true ? "in front" : "behind"), window \(key ? "key" : "not key"), "
            + "\(AppVisibility.isOnScreen ? "on screen" : "not on screen")"
    }
}
