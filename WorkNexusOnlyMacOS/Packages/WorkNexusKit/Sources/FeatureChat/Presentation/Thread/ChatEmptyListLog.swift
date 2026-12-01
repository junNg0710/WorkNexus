/// Not in the Flutter app.
import AppKit
import CoreDomain
import CoreUI
import Foundation

/// A chat on screen that has messages and shows none of them. Seen first on 30 Nov 2026: the header and the input were
/// there, the list was blank in every chat already built, and only a restart brought the messages back; it could not be
/// made to happen again. A user's log (1 Dec 2026) showed it again: every row placed, the list at its very end, and nothing
/// drawn, not even the mark under the newest message - and the app was quit by force a few minutes later.
///
/// So when a list finds itself like that, what it knows about itself goes to the log, and the list is built again (a new
/// scroll view over the same messages), a few times at most per chat; whether that brought the messages back is logged
/// too. Kept by the chat's message view across those builds, as a plain reference: it never redraws anything itself.
@MainActor
final class ChatEmptyListLog {
    /// How long a list may show nothing before it is noted: an opening chat has no row on screen for a few frames.
    static let patience: Duration = .seconds(1)
    /// Between two notes of one list that is not built again.
    static let gap: TimeInterval = 30
    /// How many times one chat's list is built again before it is left as it is (and only noted).
    static let rebuilds = 3
    /// The event of a list scrolled until no row of it was on screen.
    static let rowsLeft = "its rows left the screen"

    /// What a list knows about itself.
    struct Reading: Equatable {
        var chat: String
        /// What happened a moment before: "opened", "back on screen", `rowsLeft`.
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

    /// Which build of the list is on screen; a reading from one already replaced is not taken.
    private(set) var build = 0
    /// The list was just built again and has not been read since.
    private var checking = false
    private var last = Date.distantPast
    private let write: (String) -> Void
    private let window: () -> String

    init(write: @escaping (String) -> Void = { Diagnostics.info("chat", $0) }, window: @escaping () -> String = ChatEmptyListLog.windowNow) {
        self.write = write; self.window = window
    }

    /// Messages there are, the chat is the one on screen, and no row of it is.
    static func isBlank(_ r: Reading) -> Bool { r.onScreen && r.rows > 0 && r.visible == 0 }

    /// A blank list that cannot be anything but broken. One scrolled into the middle of a message taller than the screen
    /// has no row a tenth on screen either, so a list only scrolled is built again only when it reached its end, where
    /// the mark under the newest message is always there to see. Nor one jumped to an old message: built again, it would
    /// lose the place.
    static func needsRebuild(_ r: Reading) -> Bool {
        isBlank(r) && !r.around && (r.after != rowsLeft || r.metrics.atEnd)
    }

    /// Takes `reading` from build `build` of the list: writes it to the log when the list is blank, and says whether the
    /// list is to be built again (`build` has then moved on).
    @discardableResult
    func note(_ reading: Reading, build: Int, now: Date = Date()) -> Bool {
        guard build == self.build else { return false }
        if checking, reading.onScreen {
            checking = false
            if !Self.isBlank(reading) {
                write("Chat \(reading.chat.prefix(8)) shows its messages again after its list was built again: "
                    + "\(reading.visible) of \(reading.rows) rows on screen")
                return false
            }
        }
        guard Self.isBlank(reading) else { return false }
        if Self.needsRebuild(reading), self.build < Self.rebuilds {
            self.build += 1; checking = true; last = now
            write(Self.line(reading, window: window()) + "; building the list again (\(self.build) of \(Self.rebuilds))")
            return true
        }
        guard now.timeIntervalSince(last) >= Self.gap else { return false }
        last = now
        let left = self.build == Self.rebuilds ? "; built again \(Self.rebuilds) times already, left as it is" : ""
        write(Self.line(reading, window: window()) + left)
        return false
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
