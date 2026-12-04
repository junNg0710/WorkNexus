#if DEBUG
import AppKit
import SharedKit

/// `WN_DEMO_SPOTLIGHT=<query>` opens the app's search with that typed. With `WN_DEMO_SPOTLIGHT_ROUNDS=<n>` it opens and
/// closes it n times - by ⌘K, as the menu takes the key - and prints each time what holds the keyboard in the window:
/// the search's own field, or something of the page behind it. `WN_DEMO_SPOTLIGHT_STEAL=1` has a text view of the page
/// take the keyboard while the search is open, to see the search take it back. `WN_DEMO_SPOTLIGHT_ELSEWHERE=1`: before
/// each ⌘K another window of the app (a panel with a field, as a list's popover left from a dialog) is the key one - the
/// demo then waits until the Mac has been left alone for 20 s, makes itself the active app for the rounds, and gives the
/// front back to the app that had it.
@MainActor
enum SpotlightFocusBench {
    static func run(shell: ShellModel) {
        let env = ProcessInfo.processInfo.environment
        guard env["WN_DEMO_SPOTLIGHT"] != nil else { return }
        let rounds = Int(env["WN_DEMO_SPOTLIGHT_ROUNDS"] ?? "") ?? 0
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(4))
            guard rounds > 0 else { shell.spotlightOpen = true; return }
            let elsewhere = env["WN_DEMO_SPOTLIGHT_ELSEWHERE"] == "1"
            var previous: NSRunningApplication?
            if elsewhere {
                while idleSeconds() < 20 { try? await Task.sleep(for: .seconds(2)) }
                previous = NSWorkspace.shared.frontmostApplication
                NSApp.activate(ignoringOtherApps: true)
                window?.makeKeyAndOrderFront(nil)
                try? await Task.sleep(for: .milliseconds(500))
            }
            defer { if let previous { previous.activate() } }
            for round in 1...rounds {
                var other: NSPanel?
                if elsewhere { other = otherKeyWindow() }
                say("PROBE spotlight \(round) before: \(keyboardHolder())")
                let byMenu = pressSearchKey()
                if !byMenu { shell.spotlightOpen = true }
                var waited = 0
                for ms in [50, 300, 1200] {
                    try? await Task.sleep(for: .milliseconds(ms - waited)); waited = ms
                    say("PROBE spotlight \(round) +\(ms) ms (\(byMenu ? "menu" : "model")): \(keyboardHolder())")
                    if ms == 300, env["WN_DEMO_SPOTLIGHT_STEAL"] == "1", let window, let thief = pageTextView(in: window.contentView) {
                        say("PROBE spotlight \(round) a page's text view takes the keyboard: \(window.makeFirstResponder(thief))")
                    }
                }
                say("PROBE spotlight \(round) key window: \(NSApp.keyWindow.map { String(describing: type(of: $0)) } ?? "none")")
                shell.spotlightOpen = false
                other?.close()
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    private static var window: NSWindow? { NSApp.windows.first { $0.canBecomeMain } }

    /// What the window's keys go to now.
    private static func keyboardHolder() -> String {
        guard let window else { return "no window" }
        let state = "window key \(window.isKeyWindow), app active \(NSApp.isActive), key \(NSApp.keyWindow.map { String(describing: type(of: $0)) } ?? "none"): "
        guard let responder = window.firstResponder else { return state + "nothing" }
        if let editor = responder as? NSTextView, editor.isFieldEditor, let field = editor.delegate as? NSTextField {
            let r = editor.selectedRange(), length = (editor.string as NSString).length
            return state + "field \"\(field.placeholderString ?? "")\" (\(type(of: field))), selected \(r.location)+\(r.length) of \(length)"
        }
        return state + String(describing: type(of: responder))
    }

    private static func idleSeconds() -> Double {
        [CGEventType.keyDown, .leftMouseDown, .mouseMoved, .scrollWheel]
            .map { CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: $0) }.min() ?? 0
    }

    /// Another window of the app, key, with a field taking the keys.
    private static func otherKeyWindow() -> NSPanel {
        let panel = NSPanel(contentRect: NSRect(x: 200, y: 200, width: 240, height: 60), styleMask: [.titled, .utilityWindow], backing: .buffered, defer: false)
        panel.isReleasedWhenClosed = false
        let field = NSTextField(frame: NSRect(x: 10, y: 15, width: 220, height: 24))
        panel.contentView?.addSubview(field)
        panel.makeKeyAndOrderFront(nil)
        panel.makeFirstResponder(field)
        return panel
    }

    /// A text view of the page (the chat's input), not a field's editor.
    private static func pageTextView(in view: NSView?) -> NSTextView? {
        guard let view else { return nil }
        if let text = view as? NSTextView, !text.isFieldEditor { return text }
        for sub in view.subviews { if let found = pageTextView(in: sub) { return found } }
        return nil
    }

    /// ⌘K as the menu bar takes it; false when no menu item answers to it.
    private static func pressSearchKey() -> Bool {
        guard let window, let event = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: .command,
                                                       timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                                                       context: nil, characters: "k", charactersIgnoringModifiers: "k", isARepeat: false, keyCode: 40)
        else { return false }
        return NSApp.mainMenu?.performKeyEquivalent(with: event) ?? false
    }

    private static func say(_ line: String) {
        let t = String(format: "%.2f", Date().timeIntervalSince1970.truncatingRemainder(dividingBy: 1000))
        FileHandle.standardError.write(Data(("\(line) t \(t)\n").utf8))
    }
}
#endif
