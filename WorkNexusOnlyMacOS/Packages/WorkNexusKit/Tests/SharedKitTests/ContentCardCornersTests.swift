import AppKit
import CoreDomain
import CoreUI
import SwiftUI
import XCTest
@testable import SharedKit

/// The content card rounds its own four corners and nothing inside it. Around an AppKit view (a chat's list of messages,
/// the list of chats) SwiftUI draws each plain fill as a layer of its own, and with the card's background given as a
/// rounded shape every one of those layers took the card's radius: a chat's header, its input and the list of chats each
/// showed four rounded corners, with gaps where they meet.
@MainActor
final class ContentCardCornersTests: XCTestCase {
    private struct Native: NSViewRepresentable {
        func makeNSView(context: Context) -> NSScrollView { NSScrollView() }
        func updateNSView(_ view: NSScrollView, context: Context) {}
    }

    /// A list beside a header, a native list and an input, as the chat lays them out.
    private struct Panes: View {
        @Environment(\.appTheme) private var theme
        var body: some View {
            HStack(spacing: 0) {
                VStack(spacing: 0) { Native() }.frame(width: 120).background(theme.colors.panel)
                VStack(spacing: 0) {
                    Text(verbatim: "header").frame(maxWidth: .infinity).frame(height: 40).background(theme.colors.panel)
                    Native()
                    Text(verbatim: "input").frame(maxWidth: .infinity).frame(height: 40).background(theme.colors.panel)
                }
            }
        }
    }

    func testOnlyTheCardItselfIsRounded() {
        let size = CGSize(width: 480, height: 320)
        let host = NSHostingView(rootView: ContentCard { Panes() }.environment(\.appTheme, AppTheme(settings: AppSettings()))
            .frame(width: size.width, height: size.height))
        host.frame = CGRect(origin: .zero, size: size)
        let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.contentView = host
        window.orderBack(nil)
        defer { window.orderOut(nil) }
        host.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.4))
        host.layoutSubtreeIfNeeded(); host.displayIfNeeded()

        var fills = 0
        var rounded: [String] = []
        func walk(_ layer: CALayer) {
            if layer.backgroundColor != nil {
                fills += 1
                let frame = layer.convert(layer.bounds, to: host.layer)
                // A fill inside the card that does not span it: a pane, never the card.
                if layer.cornerRadius > 0, frame.width < size.width - 1 || frame.height < size.height - 1 {
                    rounded.append("\(Int(frame.width))x\(Int(frame.height)) r=\(layer.cornerRadius)")
                }
            }
            layer.sublayers?.forEach(walk)
        }
        host.layer.map(walk)
        XCTAssertGreaterThan(fills, 0, "the panes were not drawn as layers: this test sees nothing")
        XCTAssertEqual(rounded, [], "panes inside the card took its rounded corners")
    }
}
