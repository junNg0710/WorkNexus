import AppKit
import SwiftUI
import XCTest
@testable import CoreUI

@MainActor
final class KeptHostsTests: XCTestCase {
    @Observable final class Shown { var key = "a" }

    private struct Stack: View {
        let state: Shown
        var body: some View {
            KeptHosts(shown: state.key, keys: ["a", "b", "c"].filter { $0 <= state.key || $0 == "a" }) { key in
                Text(key).frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    private func hosts(in root: NSView) -> KeptHostsView? {
        if let v = root as? KeptHostsView { return v }
        for s in root.subviews { if let v = hosts(in: s) { return v } }
        return nil
    }

    func testTheShownPlaceFillsTheStackAndTheOthersAreHidden() {
        let state = Shown()
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 400, height: 300), styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView = NSHostingView(rootView: Stack(state: state))
        window.contentView?.layoutSubtreeIfNeeded()
        for key in ["b", "c", "a"] {
            state.key = key
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
            window.contentView?.layoutSubtreeIfNeeded()
            guard let view = hosts(in: window.contentView!) else { return XCTFail("no KeptHostsView") }
            let shown = view.subviews.filter { !$0.isHidden }
            XCTAssertEqual(shown.count, 1, "showing \(key)")
            XCTAssertEqual(shown.first?.frame.size, view.bounds.size, "showing \(key)")
            XCTAssertEqual(view.bounds.size, NSSize(width: 400, height: 300), "showing \(key)")
        }
    }
}
