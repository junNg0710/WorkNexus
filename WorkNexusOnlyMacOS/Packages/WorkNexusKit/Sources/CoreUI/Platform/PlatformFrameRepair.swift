/// Not in the Flutter app.
import AppKit
import CoreDomain

/// Puts right a container view of SwiftUI's that was left smaller than the list it holds.
///
/// SwiftUI gives every `ScrollView` an AppKit scroll view inside a container view of its own, and sizes the two
/// together. Seen on 1 Dec 2026, in a zoomed window: a side panel's list drawn where it belonged while every click on
/// it died, AppKit finding the window's root view under the pointer. That is what a container left smaller than its
/// scroll view does - the list draws past the container, but AppKit looks for a click's target inside a view's bounds
/// only - and SwiftUI does not put it right by itself until the window changes size (un-zooming did). How a container
/// comes to be left behind is not known: resizing, zooming, another display and a list kept behind another were all
/// tried and none did it.
///
/// So before a click is handed on, the window's containers are looked over; one found short is grown to hold its
/// scroll view again, and the log says what it was, for the next step towards the cause.
@MainActor
public final class PlatformFrameRepair {
    public static let shared = PlatformFrameRepair()
    private var monitor: Any?

    /// A container and the scroll view that no longer fits in it.
    struct Short {
        let container: NSView
        let scroll: NSScrollView
    }

    /// How far a scroll view may reach past its container before it counts (frames are whole points; half is rounding).
    static let slack: CGFloat = 1

    /// Whether views of each class are SwiftUI's containers, by class: naming a class costs more than a click should.
    private static var containers: [ObjectIdentifier: Bool] = [:]

    static func isContainer(_ view: NSView) -> Bool {
        let kind = ObjectIdentifier(type(of: view))
        if let known = containers[kind] { return known }
        let named = String(describing: type(of: view)).hasPrefix("PlatformContainer")
        containers[kind] = named
        return named
    }

    /// The containers under `root` whose scroll view reaches past their bounds.
    static func shortContainers(under root: NSView) -> [Short] {
        var found: [Short] = []
        func walk(_ view: NSView) {
            for child in view.subviews {
                if let scroll = child as? NSScrollView, isContainer(view), !view.bounds.insetBy(dx: -slack, dy: -slack).contains(scroll.frame) {
                    found.append(Short(container: view, scroll: scroll))
                }
                walk(child)
            }
        }
        walk(root)
        return found
    }

    /// Grows every short container of `window` to hold its scroll view. Returns what was put right, one line each.
    @discardableResult
    public static func repair(in window: NSWindow) -> [String] {
        guard let root = window.contentView else { return [] }
        return shortContainers(under: root).map { short in
            let was = short.container.frame.size, needs = short.scroll.frame
            let place = short.scroll.convert(short.scroll.bounds, to: nil)
            let whole = short.container.bounds.union(needs)
            short.container.frame = short.container.superview.map { short.container.convert(whole, to: $0) } ?? whole
            return "its container was \(Int(was.width))×\(Int(was.height)) around a list of \(Int(needs.width))×\(Int(needs.height)) "
                + "at \(Int(place.minX)),\(Int(window.frame.height - place.maxY))"
        }
    }

    /// The wide views near the root of `window` that end left of `point` (in the window) on its own line: what a click
    /// made again is logged with. Every dead click of 1 Dec 2026 lay right of the window's width before it was zoomed, so
    /// the view left behind may be one above the lists' containers, which `repair` does not look at.
    static func viewsEnding(leftOf point: NSPoint, in window: NSWindow, depth: Int = 3, limit: Int = 4) -> [String] {
        guard let root = window.contentView else { return [] }
        var found: [String] = []
        func walk(_ view: NSView, _ level: Int) {
            for child in view.subviews where found.count < limit && !child.isHidden {
                let frame = child.convert(child.bounds, to: nil)
                if frame.width >= root.bounds.width / 3, frame.minY <= point.y, point.y <= frame.maxY, frame.maxX < point.x {
                    found.append("\(String(describing: type(of: child)).prefix(24)) \(Int(frame.minX))…\(Int(frame.maxX))")
                }
                if level < depth { walk(child, level + 1) }
            }
        }
        walk(root, 1)
        return found
    }

    /// The window as far as it may tell why: its size, whether it is zoomed, and the screen it is on.
    static func describe(_ window: NSWindow) -> String {
        let screen = window.screen.map { "a \(Int($0.frame.width))×\(Int($0.frame.height)) screen ×\(Int($0.backingScaleFactor))" } ?? "no screen"
        return "window \(Int(window.frame.width))×\(Int(window.frame.height))\(window.isZoomed ? " zoomed" : "") on \(screen)"
    }

    /// Starts looking the window over at every press of a mouse button, once: before the press is handed on, so the very
    /// click that would have died lands.
    public func start() {
        guard monitor == nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]) { event in
            MainActor.assumeIsolated {
                guard let window = event.window, window.canBecomeMain else { return }
                let repaired = Self.repair(in: window)
                guard !repaired.isEmpty else { return }
                Diagnostics.warning("ui", "A list could not be clicked: \(repaired.joined(separator: "; ")). Put right before the click. \(Self.describe(window))")
            }
            return event
        }
    }
}
