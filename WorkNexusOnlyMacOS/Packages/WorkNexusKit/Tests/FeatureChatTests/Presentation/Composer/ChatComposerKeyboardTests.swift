import AppKit
import SwiftUI
import XCTest
@testable import FeatureChat

/// A chat's input takes the keyboard when its chat comes on screen - never while it is built behind another one, where
/// it took the keys out of the input being typed in, or out of the app's search (⌘K).
@MainActor
final class ChatComposerKeyboardTests: XCTestCase {
    private struct Input: View {
        let model: ChatComposerModel
        let onScreen: Bool
        @State private var height: CGFloat = 0

        var body: some View {
            ChatComposerTextView(model: model, font: .systemFont(ofSize: 14), textColor: .textColor, accent: .controlAccentColor,
                                 revision: model.revision, focusTick: model.focusTick, resetUndoTick: model.resetUndoTick, onScreen: onScreen,
                                 onKey: { _ in false }, onPaste: { false }, onChange: {}, contentHeight: $height)
                .frame(width: 300, height: 40)
        }
    }

    /// Lets the view update and what it put on the main queue run.
    private func settle(_ host: NSView) async {
        for _ in 0..<5 {
            host.layoutSubtreeIfNeeded()
            await withCheckedContinuation { done in DispatchQueue.main.async { done.resume() } }
        }
    }

    func testAnInputBuiltBehindAnotherChatLeavesTheKeyboardWhereItIs() async {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 400, height: 200), styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        // What is being typed in: the app's search, say.
        let field = NSTextField(frame: NSRect(x: 0, y: 150, width: 200, height: 24))
        let model = ChatComposerModel()
        let host = NSHostingView(rootView: Input(model: model, onScreen: false))
        host.frame = NSRect(x: 0, y: 0, width: 300, height: 40)
        let content = NSView(frame: NSRect(x: 0, y: 0, width: 400, height: 200))
        content.addSubview(field); content.addSubview(host)
        window.contentView = content
        XCTAssertTrue(window.makeFirstResponder(field))

        await settle(host)
        XCTAssertFalse(window.firstResponder is ComposerNSTextView, "built behind another chat, it took the keyboard")
        // Asked for the keyboard while behind (nothing does, but nothing should get it either).
        model.requestFocus()
        await settle(host)
        XCTAssertFalse(window.firstResponder is ComposerNSTextView)

        // Its chat is shown: now the keyboard is its own.
        host.rootView = Input(model: model, onScreen: true)
        await settle(host)
        XCTAssertTrue(window.firstResponder is ComposerNSTextView)
    }

    func testTheInputOfTheChatOnScreenTakesTheKeyboardAsItIsMade() async {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 400, height: 200), styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        let host = NSHostingView(rootView: Input(model: ChatComposerModel(), onScreen: true))
        host.frame = NSRect(x: 0, y: 0, width: 300, height: 40)
        window.contentView = host
        await settle(host)
        XCTAssertTrue(window.firstResponder is ComposerNSTextView)
    }
}
