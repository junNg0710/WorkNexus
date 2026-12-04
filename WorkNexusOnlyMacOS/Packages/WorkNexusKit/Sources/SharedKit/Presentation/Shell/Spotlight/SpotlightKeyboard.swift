/// Not in the Flutter app.
import AppKit
import CoreDomain
import SwiftUI

/// Keeps the keyboard in the search's field for as long as the search is open - at AppKit's level, where SwiftUI's own
/// focus does not look: something that takes it there directly (a chat's input as it was built, a list's popover left
/// over from a dialog, the window not being the key one when the app comes back) left SwiftUI sure the field had it
/// while the keys went elsewhere. Put behind the field's row; it takes no clicks.
struct SpotlightKeyboard: NSViewRepresentable {
    /// Select what the field holds when it first has the keyboard: the last search, ready to be typed over.
    let selectsText: Bool

    func makeNSView(context: Context) -> KeeperView { KeeperView(selectsText: selectsText) }
    func updateNSView(_ view: KeeperView, context: Context) {}
    static func dismantleNSView(_ view: KeeperView, coordinator: ()) { view.stop() }

    final class KeeperView: NSView {
        /// How often it looks whether the field still has the keyboard.
        static let checkEvery: TimeInterval = 0.25
        /// For this long after the search opens it also makes the window the key one (later the user may have moved
        /// on to another window of the app on purpose).
        static let claimFor: TimeInterval = 1

        private let selectsText: Bool
        private weak var field: NSTextField?
        private var timer: Timer?
        private var observers: [NSObjectProtocol] = []
        private var opened = Date()
        private var hadIt = false

        init(selectsText: Bool) {
            self.selectsText = selectsText
            super.init(frame: .zero)
        }

        required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func viewDidMoveToWindow() {
            stop()
            guard let window else { return }
            opened = Date()
            let center = NotificationCenter.default
            observers = [
                center.addObserver(forName: NSWindow.didBecomeKeyNotification, object: window, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated { self?.hold(claim: false, why: "the window became key") }
                },
                center.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated { self?.hold(claim: true, why: "the app came back") }
                },
            ]
            timer = Timer.scheduledTimer(withTimeInterval: Self.checkEvery, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    self.hold(claim: Date().timeIntervalSince(self.opened) < Self.claimFor, why: "checked")
                }
            }
            DispatchQueue.main.async { [weak self] in self?.hold(claim: true, why: "opened") }
        }

        func stop() {
            timer?.invalidate(); timer = nil
            observers.forEach(NotificationCenter.default.removeObserver)
            observers = []
        }

        /// Gives the field the keyboard if anything else in the window has it; `claim`: the window too, if the app is
        /// the active one and another of its windows is key.
        private func hold(claim: Bool, why: String) {
            #if DEBUG
            if ProcessInfo.processInfo.environment["WN_DEMO_SPOTLIGHT_NOKEEPER"] == "1" { return }
            #endif
            guard let window, let field = field ?? find(in: window) else { return }
            self.field = field
            if claim, NSApp.isActive, !window.isKeyWindow, window.attachedSheet == nil {
                Diagnostics.info("search", "The search took the keys back from \(Self.describe(NSApp.keyWindow)) (\(why))")
                window.makeKeyAndOrderFront(nil)
            }
            if !Self.holds(field, in: window) {
                let before = Self.describe(window.firstResponder)
                guard window.makeFirstResponder(field) else { return }
                if hadIt { Diagnostics.info("search", "The search took the keyboard back from \(before) (\(why))") }
            }
            guard !hadIt, Self.holds(field, in: window) else { return }
            hadIt = true
            if selectsText, let editor = window.firstResponder as? NSTextView { editor.selectAll(nil) }
        }

        /// The editable field drawn over this view: the search's own.
        private func find(in window: NSWindow) -> NSTextField? {
            let mine = convert(bounds, to: nil)
            guard mine.width > 0, let root = window.contentView else { return nil }
            var queue = [root]
            while !queue.isEmpty {
                let view = queue.removeFirst()
                if let text = view as? NSTextField, text.isEditable,
                   mine.contains(NSPoint(x: text.convert(text.bounds, to: nil).midX, y: text.convert(text.bounds, to: nil).midY)) {
                    return text
                }
                queue.append(contentsOf: view.subviews)
            }
            return nil
        }

        /// Whether `field` is being typed in: the window's field editor works for it.
        static func holds(_ field: NSTextField, in window: NSWindow) -> Bool {
            guard let editor = window.firstResponder as? NSTextView, editor.isFieldEditor else { return false }
            return (editor.delegate as? NSTextField) === field
        }

        /// What had the keyboard, for the log: its kind only, never what it holds.
        static func describe(_ thing: Any?) -> String {
            guard let thing else { return "nothing" }
            if let editor = thing as? NSTextView, editor.isFieldEditor, let owner = editor.delegate { return "a field (\(type(of: owner)))" }
            return String(describing: type(of: thing))
        }
    }
}
