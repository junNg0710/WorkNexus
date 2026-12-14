import Foundation
import Observation

/// What a search of the page came to.
enum MiniAppFindResult: Equatable {
    /// Nothing is searched for.
    case none
    case notFound
    /// A result is marked on the page; its place among all of them (from 1) when the page can tell.
    case found(index: Int?, count: Int?)
}

/// What searches a mini app's page for the find bar; the WKWebView one is `Util/WKPageFinder.swift`.
@MainActor
protocol MiniAppPageFinder: AnyObject {
    /// Called with the text searched and what came of it.
    var onResult: ((String, MiniAppFindResult) -> Void)? { get set }
    /// Marks the next result of `text` and scrolls to it (the one before with `backwards`), going round at the page's
    /// ends. `fresh` is for a text just typed or searched anew: the search starts where the marked result starts, so
    /// the result under the eyes stays while it still matches, rather than the next one being gone to.
    func find(_ text: String, backwards: Bool, fresh: Bool)
    /// Takes the marks off the page.
    func clear()
    /// The search is over: the marks go and the page has the keys again.
    func end()
}

/// The find bar of one tab of a mini app (⌘F): whether it is open, what is searched and what was found. Each tab has its
/// own, so a search stays with its page. The view draws it and types into it; the page is searched by a `MiniAppPageFinder`.
@MainActor @Observable
final class MiniAppFindModel {
    private(set) var isOpen = false
    /// The text searched for; kept when the bar closes, so opening it again starts from the last search.
    private(set) var query = ""
    private(set) var result: MiniAppFindResult = .none
    /// Goes up each time the keys are wanted in the bar's field (⌘F, also with the bar open already).
    private(set) var focusRequests = 0
    @ObservationIgnored private var finder: MiniAppPageFinder?

    func bind(_ finder: MiniAppPageFinder) {
        self.finder = finder
        finder.onResult = { [weak self] text, result in
            // An answer to a text that was typed over since is not this search's.
            guard let self, isOpen, text == query else { return }
            self.result = result
        }
    }

    /// Opens the bar with the keys in its field; what was last searched for is searched again.
    func show() {
        focusRequests += 1
        guard !isOpen else { return }
        isOpen = true
        if !query.isEmpty { finder?.find(query, backwards: false, fresh: true) }
    }

    func close() {
        guard isOpen else { return }
        isOpen = false
        result = .none
        finder?.end()
    }

    /// Searches for `text` as it is typed.
    func search(_ text: String) {
        guard isOpen, text != query else { return }
        query = text
        if text.isEmpty { result = .none; finder?.clear() } else { finder?.find(text, backwards: false, fresh: true) }
    }

    /// Goes to the next result (the one before with `backwards`). False with the bar closed: the key is the page's then.
    @discardableResult
    func step(backwards: Bool = false) -> Bool {
        guard isOpen else { return false }
        if !query.isEmpty { finder?.find(query, backwards: backwards, fresh: false) }
        return true
    }

    /// The page went somewhere else: what was found is no longer on it.
    func pageChanged() { result = .none }
}
