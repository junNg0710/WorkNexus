#if DEBUG
import AppKit
import SharedKit

/// `WN_DEMO_SPOTLIGHT=<query>` opens the app's search with that typed. With `WN_DEMO_SPOTLIGHT_ROUNDS=<n>` it opens and
/// closes it n times - by ⌘K, as the menu takes the key - and prints each time what holds the keyboard in the window:
/// the search's own field, or something of the page behind it. `WN_DEMO_SPOTLIGHT_STEAL=1` has a text view of the page
/// take the keyboard while the search is open, to see the search take it back.
@MainActor
enum SpotlightFocusBench {
    static func run(shell: ShellModel) {
        let env = ProcessInfo.processInfo.environment
        guard env["WN_DEMO_SPOTLIGHT"] != nil else { return }
        let rounds = Int(env["WN_DEMO_SPOTLIGHT_ROUNDS"] ?? "") ?? 0
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(4))
            guard rounds > 0 else { shell.spotlightOpen = true; return }
            for round in 1...rounds {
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
                shell.spotlightOpen = false
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    private static var window: NSWindow? { NSApp.windows.first { $0.canBecomeMain } }

    /// What the window's keys go to now.
    private static func keyboardHolder() -> String {
        guard let window else { return "no window" }
        let state = "window key \(window.isKeyWindow), app active \(NSApp.isActive): "
        guard let responder = window.firstResponder else { return state + "nothing" }
        if let editor = responder as? NSTextView, editor.isFieldEditor, let field = editor.delegate as? NSTextField {
            return state + "field \"\(field.placeholderString ?? "")\" (\(type(of: field)))"
        }
        return state + String(describing: type(of: responder))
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
