import AppKit
import SwiftUI
import WebKit

/// Ported from: lib/features/mini_apps/presentation/widgets/mini_app_web_view.dart
/// The web page of a tab of a mini app, with the app's answers to what the page asks for (`MiniAppWebDelegate`), the
/// capabilities the app lends it (notifications, saved login) and its own windows. What the page does is reported to the
/// tab's `MiniAppBrowserModel`, which also keeps the web view (a tab a page opened arrives with its own).
///
/// A page kept behind the one on screen (another app on the rail, another tab, the mini apps while a different place is
/// shown) stays in the window, only see-through - and a web view in a window counts as on screen: every such page went on
/// drawing itself and running its animations at the display's rate, taking frames from whatever the user was looking at.
/// While `shown` is false the web view is hidden for real (`WebViewHolder`), so the page knows it is in the background
/// (`document.hidden`): it stops drawing and its timers slow down, as a browser's background tabs do. It keeps running -
/// its sockets, its notifications - and is there at once when shown again.
struct MiniAppWebView: NSViewRepresentable {
    let app: MiniApp
    let model: MiniAppsModel
    let tabs: MiniAppTabsModel
    let browser: MiniAppBrowserModel
    var shown = true

    @MainActor
    func makeNSView(context: Context) -> WebViewHolder {
        let holder = WebViewHolder()
        holder.hold(browser.parts?.web ?? MiniAppWebParts.make(app: app, model: model, browser: browser, tabs: tabs).web)
        Self.show(shown, holder)
        return holder
    }

    func updateNSView(_ holder: WebViewHolder, context: Context) { Self.show(shown, holder) }

    /// Hides `view` unless `shown`, touching it only when that changes.
    @MainActor
    static func show(_ shown: Bool, _ view: NSView) {
        if view.isHidden == shown { view.isHidden = !shown }
    }
}

/// A window the page opened, shown inside the app; hidden with the page that opened it (`WebViewHolder`).
struct HostedWebView: NSViewRepresentable {
    let web: WKWebView
    var shown = true

    func makeNSView(context: Context) -> WebViewHolder {
        let holder = WebViewHolder()
        holder.hold(web)
        MiniAppWebView.show(shown, holder)
        return holder
    }

    func updateNSView(_ holder: WebViewHolder, context: Context) {
        holder.hold(web)
        MiniAppWebView.show(shown, holder)
    }
}

/// The view a web view sits in, filling it, and what is hidden while the page is not on screen - never the web view
/// itself. A hidden `WKWebView` still takes every drag over the room it covers: WebKit answers AppKit's search for where a
/// drag would land without asking whether it is hidden. A page kept behind the chat swallowed every file dragged onto the
/// chat that way (no drop hint, nothing dropped). AppKit's search leaves out what is under a hidden view, and the web view
/// inside still knows it is not on screen.
final class WebViewHolder: NSView {
    private(set) var web: WKWebView?

    /// Puts `web` in this view (taking it from wherever it was), filling it.
    func hold(_ web: WKWebView) {
        guard web.superview !== self else { return }
        if let old = self.web, old.superview === self { old.removeFromSuperview() }
        web.isHidden = false
        web.frame = bounds
        web.autoresizingMask = [.width, .height]
        addSubview(web)
        self.web = web
    }
}
