import AppKit
import CoreDomain
import WebKit
import XCTest
@testable import FeatureMiniApps

/// A mini app's page is as dark or as light as the app around it, in a real WKWebView (local HTML only, no network).
@MainActor
final class MiniAppLookTests: XCTestCase {
    private var site = ""
    private var harness: Harness!

    private func page(_ css: String, _ body: String = "", head: String = "") -> String {
        "<html><head>\(head)<style>body{margin:0;min-height:900px}\(css)</style></head><body><p>Hello</p>\(body)</body></html>"
    }
    private let photo = "<img id='photo' src='data:image/png;base64,iVBORw0KGgo=' width=10 height=10>"

    /// A tab showing `html` in an app that looks `dark` or light.
    private func open(_ html: String, dark: Bool) async throws -> WKWebView {
        site = "https://\(UUID().uuidString.lowercased()).example.com/"
        harness = try await Harness()
        let a = app("look-test", site)
        await harness.seed([a])
        // On screen, so the model keeps its tabs.
        harness.model.show(a.id)
        let browser = harness.model.tabsModel(for: a).selected
        let web = MiniAppWebParts.make(app: a, model: harness.model, browser: browser, loadInitialPage: false).web
        look(web, dark: dark)
        web.frame = NSRect(x: 0, y: 0, width: 800, height: 600)
        web.loadHTMLString(html, baseURL: URL(string: site))
        for _ in 0..<500 where web.isLoading || web.url == nil { try await Task.sleep(for: .milliseconds(10)) }
        if web.isLoading || web.url == nil { throw XCTSkip("WebKit did not load a page in this environment") }
        return web
    }
    private func look(_ web: WKWebView, dark: Bool) { web.appearance = NSAppearance(named: dark ? .darkAqua : .aqua) }
    private func js(_ web: WKWebView, _ source: String) async throws -> String { "\(try await web.evaluateJavaScript(source) ?? "nil")" }
    private func turned(_ web: WKWebView) async throws -> Bool { try await js(web, "getComputedStyle(document.documentElement).filter") != "none" }
    private func waitFor(_ expected: Bool, _ web: WKWebView, _ what: String) async throws {
        for _ in 0..<160 { if try await turned(web) == expected { return }; try await Task.sleep(for: .milliseconds(25)) }
        XCTFail("not in time: \(what)")
    }
    /// Past every look the script takes at a page that just loaded.
    private func settled() async throws { try await Task.sleep(for: .milliseconds(1700)) }

    func testAPageWithOneLookIsTurnedToTheAppsAndItsPicturesAreNot() async throws {
        let web = try await open(page("body{background:#fff;color:#111}", photo), dark: true)
        try await waitFor(true, web, "a light page in a dark app")
        let picture = try await js(web, "getComputedStyle(document.getElementById('photo')).filter")
        XCTAssertTrue(picture.contains("contrast"), "a picture is turned back: \(picture)")
        // The app turns light: so does the page, at once and by itself.
        look(web, dark: false)
        try await waitFor(false, web, "the app turned light")
        look(web, dark: true)
        try await waitFor(true, web, "and dark again")
    }

    func testADarkPageIsTurnedInALightApp() async throws {
        let web = try await open(page("body{background:#10141a;color:#eee}"), dark: false)
        try await waitFor(true, web, "a dark page in a light app")
    }

    func testAPageThatFollowsTheAppIsLeftAlone() async throws {
        let css = "body{background:#fff}@media (prefers-color-scheme: dark){body{background:#111;color:#eee}}"
        let web = try await open(page(css), dark: true)
        try await settled()
        var isTurned = try await turned(web)
        XCTAssertFalse(isTurned)
        look(web, dark: false)
        try await settled()
        isTurned = try await turned(web)
        XCTAssertFalse(isTurned)
        // With no colours of its own, only the scheme it says it can draw itself in.
        let bare = try await open(page("", head: "<meta name='color-scheme' content='light dark'>"), dark: true)
        try await settled()
        isTurned = try await turned(bare)
        XCTAssertFalse(isTurned)
    }

    /// The page's own switch (GitLab's colour mode, a site's moon button) is heard: a class on the root element.
    func testThePagesOwnSwitchIsFollowed() async throws {
        let web = try await open(page("body{background:#fff}html.dark body{background:#111}"), dark: true)
        try await waitFor(true, web, "light")
        _ = try await js(web, "document.documentElement.className='dark';1")
        try await waitFor(false, web, "the page went dark itself")
    }

    func testAFrameOfTheSiteIsJudgedByWhatItShowsAndItsPicturesAreTurnedBack() async throws {
        let inner = "<body style='background:#fff;margin:0'><img id=photo src=x width=10 height=10></body>"
        let web = try await open(page("body{background:#111}iframe{position:fixed;inset:0;width:100%;height:100%;border:0}",
                                      "<iframe id=f srcdoc=\"\(inner)\"></iframe>"), dark: true)
        try await waitFor(true, web, "the light frame covers the dark page")
        for _ in 0..<80 {
            let f = try await js(web, "(function(){var d=document.getElementById('f').contentDocument;return getComputedStyle(d.getElementById('photo')).filter})()")
            if f.contains("contrast") { return }
            try await Task.sleep(for: .milliseconds(25))
        }
        XCTFail("the frame's picture stayed turned")
    }

    func testAnAppCanKeepItsSitesColors() async throws {
        let web = try await open(page("body{background:#fff}"), dark: true)
        addTeardownBlock { @MainActor in UserDefaults.standard.removeObject(forKey: UserDefaultsMiniAppOwnColors.key) }
        try await waitFor(true, web, "matched")
        harness.model.setKeepsOwnColors("look-test", true)
        XCTAssertTrue(harness.model.keepsOwnColors("look-test"))
        try await waitFor(false, web, "its own colours, at once")
        web.loadHTMLString(page("body{background:#fff}"), baseURL: URL(string: site))
        try await settled()
        let again = try await turned(web)
        XCTAssertFalse(again, "and on its next page")
        harness.model.setKeepsOwnColors("look-test", false)
        try await waitFor(true, web, "matched again")
    }

    func testThePageCannotReachTheScript() async throws {
        let web = try await open(page("body{background:#fff}"), dark: true)
        let seen = try await js(web, "typeof window.__wnLook")
        XCTAssertEqual(seen, "undefined")
    }

    func testTheChoiceIsKept() {
        let name = "look-\(UUID().uuidString)"
        let d = UserDefaults(suiteName: name)!
        defer { d.removePersistentDomain(forName: name) }
        UserDefaultsMiniAppOwnColors(d).appIds = ["a", "b"]
        XCTAssertEqual(UserDefaultsMiniAppOwnColors(d).appIds, ["a", "b"])
    }
}
