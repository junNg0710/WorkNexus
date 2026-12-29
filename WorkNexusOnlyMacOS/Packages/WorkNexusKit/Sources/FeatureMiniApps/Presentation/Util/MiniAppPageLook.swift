import Foundation
import WebKit

/// New (no Dart counterpart): which mini apps keep their sites' own colours (`MiniAppLookCapability` leaves them alone).
@MainActor
protocol MiniAppOwnColorsMemory: AnyObject {
    var appIds: Set<String> { get set }
}

/// Forgets with the process (tests, previews).
@MainActor
final class InMemoryMiniAppOwnColors: MiniAppOwnColorsMemory {
    var appIds: Set<String> = []
    init() {}
}

@MainActor
final class UserDefaultsMiniAppOwnColors: MiniAppOwnColorsMemory {
    static let key = "miniApps.ownColors"
    private let defaults: UserDefaults
    init(_ defaults: UserDefaults = .standard) { self.defaults = defaults }
    var appIds: Set<String> {
        get { Set(defaults.stringArray(forKey: Self.key) ?? []) }
        set { defaults.set(newValue.sorted(), forKey: Self.key) }
    }
}

/// New (no Dart counterpart): a mini app's page is as dark or as light as the app around it.
///
/// A web view already tells its page the app's look (`prefers-color-scheme` is that of the window it sits in), and a site
/// that follows it is left alone. Many do not: they have one look, or the account on the site is set to one. The script
/// (`MiniAppLookScript`) looks at what the page really shows and, when that is the other look, turns its colours over,
/// pictures excepted. An app can be told to keep its site's own colours (`MiniAppsModel.setKeepsOwnColors`).
///
/// The script lives in a JavaScript world of its own, so a page can neither see nor call it.
@MainActor
final class MiniAppLookCapability: MiniAppPageCapability {
    static let world = WKContentWorld.world(name: "wnLook")
    /// A page starts: is the look matched for its app, and what did its site need the last time.
    static let startCall = "wnLookStart"
    /// What the page turned out to need.
    static let resultCall = "wnLookResult"

    let token: String
    /// What each site needed (by origin and wanted look) in this run: its next page is right from its first frame.
    private static var needed: [String: Bool] = [:]

    init(token: String = newMiniAppPageToken()) { self.token = token }

    var script: (source: String, atDocumentStart: Bool)? {
        (MiniAppLookScript.source.replacingOccurrences(of: "__TOKEN__", with: token), true)
    }
    var handledCalls: Set<String> { [Self.startCall, Self.resultCall] }
    var contentWorld: WKContentWorld { Self.world }

    func handle(_ name: String, args: [Any], page: MiniAppPageContext) async -> Any? {
        guard let dark = args.first as? Bool else { return nil }
        let key = page.frameOrigin.map { "\($0)|\(dark)" }
        switch name {
        case Self.startCall:
            var answer: [String: Any] = ["match": !page.model.ownColors.contains(page.app().id)]
            if let key, let last = Self.needed[key] { answer["turn"] = last }
            return answer
        case Self.resultCall:
            if let key, args.count > 1, let turn = args[1] as? Bool { Self.needed[key] = turn }
            return nil
        default: return nil
        }
    }

    /// Tells the page `web` shows whether to match the app's look from now on.
    static func setMatches(_ on: Bool, in web: WKWebView) {
        web.evaluateJavaScript("window.__wnLook && window.__wnLook(\(on)); null", in: nil, in: world)
    }
}
