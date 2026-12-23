/// Not in the Flutter app.
import AppKit

/// Keeps the pointing hand up while the pointer lies on a link of selectable text.
///
/// SwiftUI gives selectable text the I-beam and has no pointer of its own for a link in it, so the hand is set from the
/// text's hover handler. Set once per move it did not last: in a recording of the installed app (1.9.56, macOS 27.2)
/// the hand showed for one frame at each move and the I-beam came back for the rest - SwiftUI sets its pointer again
/// after the handler ran. Here the hand is set again at the end of every pass of the main run loop for as long as a text
/// says the pointer is on one of its links: after whatever was set in that pass, whoever set it.
///
/// The text says so from its hover handler, which is not told everything (a place kept off screen, something opening
/// over the text): the hold also ends by itself once the pointer is `reach` away from where it was last said to be on
/// a link, and does nothing while the app is not the active one. Menus track the mouse in their own run loop mode, so a
/// menu opened on a link keeps its arrow.
@MainActor
public final class LinkCursorHold {
    public static let shared = LinkCursorHold()

    /// How far the pointer may go from where a text last said it was on a link before the hold ends by itself. A move
    /// along a link says so again some thirty times a second (`PointerMovePace`), long before this.
    static let reach: CGFloat = 64

    private let mouse: () -> NSPoint
    private let isActive: () -> Bool
    private let show: () -> Void
    private var holder: UUID?
    private var heldLink: URL?
    private var place = NSPoint.zero
    private var observer: CFRunLoopObserver?

    init(mouse: @escaping () -> NSPoint = { NSEvent.mouseLocation }, isActive: @escaping () -> Bool = { NSApp?.isActive ?? false },
         show: @escaping () -> Void = { NSCursor.pointingHand.set() }) {
        self.mouse = mouse
        self.isActive = isActive
        self.show = show
    }

    /// Whether a text holds the hand up now.
    var isHolding: Bool { holder != nil }

    /// The link the pointer is on now, if any: what a right-click there may offer to copy.
    public var link: URL? { holder == nil ? nil : heldLink }

    /// The pointer is on a link (`link`) of the text `owner` now.
    public func hold(for owner: UUID, link: URL? = nil) {
        holder = owner
        heldLink = link
        place = mouse()
        show()
        watch()
    }

    /// The pointer is no longer on a link of the text `owner`. Nothing changes when another text holds the hand by now.
    public func release(_ owner: UUID) {
        guard holder == owner else { return }
        end()
    }

    /// The end of a pass of the run loop: the hand again, over whatever set another pointer in it.
    func pass() {
        guard holder != nil, isActive() else { return }
        let now = mouse()
        guard abs(now.x - place.x) <= Self.reach, abs(now.y - place.y) <= Self.reach else { end(); return }
        show()
    }

    private func end() {
        holder = nil
        heldLink = nil
        if let observer { CFRunLoopRemoveObserver(CFRunLoopGetMain(), observer, .defaultMode) }
        observer = nil
    }

    private func watch() {
        guard observer == nil else { return }
        // After Core Animation's own observer (2 000 000), in which SwiftUI draws and may set its pointer again.
        let made = CFRunLoopObserverCreateWithHandler(nil, CFRunLoopActivity.beforeWaiting.rawValue, true, CFIndex.max) { [weak self] _, _ in
            MainActor.assumeIsolated { self?.pass() }
        }
        CFRunLoopAddObserver(CFRunLoopGetMain(), made, .defaultMode)
        observer = made
    }
}
