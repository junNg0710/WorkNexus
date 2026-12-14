import AppKit
import WebKit

/// Searches a mini app's page in its `WKWebView`.
///
/// WebKit's public call (`find(_:configuration:)`) only says whether something was found. The calls Safari's own find
/// bar uses also mark every result, show which one the page is on and count them ("3 of 19"); they are not public, so
/// they are used when the web view has them and the public call otherwise (the bar then shows no count).
/// macOS's own find bar (`NSTextFinder`, which a `WKWebView` is a client of) was tried first: it counts the results but
/// its "next" stays on the second or third one.
@MainActor
final class WKPageFinder: NSObject, MiniAppPageFinder {
    var onResult: ((String, MiniAppFindResult) -> Void)?
    private weak var web: WKWebView?
    /// Whether the web view has Safari's find calls.
    let counts: Bool

    /// More results than this are not counted (as in Safari).
    static let maxCount: UInt = 1000
    private static let findString = NSSelectorFromString("_findString:options:maxCount:")
    private static let hideFindUI = NSSelectorFromString("_hideFindUI")
    private static let setFindDelegate = NSSelectorFromString("_setFindDelegate:")

    /// `_WKFindOptions`, as WebKit names them.
    private struct Options: OptionSet {
        let rawValue: UInt
        static let caseInsensitive = Options(rawValue: 1 << 0)
        static let backwards = Options(rawValue: 1 << 3)
        static let wrapAround = Options(rawValue: 1 << 4)
        static let showFindIndicator = Options(rawValue: 1 << 6)
        static let showHighlight = Options(rawValue: 1 << 7)
        static let determineMatchIndex = Options(rawValue: 1 << 9)
    }

    /// `publicOnly` leaves Safari's calls alone even when they are there (for the tests of the other way).
    init(web: WKWebView, publicOnly: Bool = false) {
        self.web = web
        counts = !publicOnly && [Self.findString, Self.hideFindUI, Self.setFindDelegate].allSatisfy(web.responds(to:))
        super.init()
        // The web view keeps its find delegate weakly; the tab's find model keeps this.
        if counts { web.perform(Self.setFindDelegate, with: self) }
    }

    func find(_ text: String, backwards: Bool, fresh: Bool) {
        guard let web, !text.isEmpty else { return }
        guard fresh else { return run(text, backwards: backwards, in: web) }
        // The marked result is the page's selection, and the same text searched again goes on to the one after it. From
        // a caret where the selection starts, the result it was on is found again; a text typed longer or shorter is
        // found from there either way.
        let collapse = "(()=>{const s=getSelection();if(s&&s.rangeCount&&!s.isCollapsed)s.collapseToStart()})()"
        web.evaluateJavaScript(collapse, in: nil, in: .defaultClient) { [weak self, weak web] _ in
            MainActor.assumeIsolated { if let self, let web { self.run(text, backwards: backwards, in: web) } }
        }
    }

    func clear() {
        guard counts, let web else { return }
        web.perform(Self.hideFindUI)
    }

    func end() {
        clear()
        guard let web, let window = web.window, window.firstResponder !== web else { return }
        window.makeFirstResponder(web)
    }

    private func run(_ text: String, backwards: Bool, in web: WKWebView) {
        guard counts else {
            let how = WKFindConfiguration()
            how.backwards = backwards; how.caseSensitive = false; how.wraps = true
            web.find(text, configuration: how) { [weak self] found in
                MainActor.assumeIsolated { self?.onResult?(text, found.matchFound ? .found(index: nil, count: nil) : .notFound) }
            }
            return
        }
        var options: Options = [.caseInsensitive, .wrapAround, .showFindIndicator, .showHighlight, .determineMatchIndex]
        if backwards { options.insert(.backwards) }
        typealias FindString = @convention(c) (AnyObject, Selector, NSString, UInt, UInt) -> Void
        let call = unsafeBitCast(web.method(for: Self.findString), to: FindString.self)
        call(web, Self.findString, text as NSString, options.rawValue, Self.maxCount)
    }

    // MARK: WebKit's find delegate (`_WKFindDelegate`)

    @objc(_webView:didFindMatches:forString:withMatchIndex:)
    func found(_ web: WKWebView, matches: UInt, text: NSString, index: Int) {
        // Past the most it counts, WebKit says "more than that" with a number that is not a count.
        let counted = matches > 0 && matches <= Self.maxCount
        onResult?(text as String, .found(index: counted && index >= 0 ? index + 1 : nil, count: counted ? Int(matches) : nil))
    }

    @objc(_webView:didFailToFindString:)
    func failed(_ web: WKWebView, text: NSString) { onResult?(text as String, .notFound) }
}
