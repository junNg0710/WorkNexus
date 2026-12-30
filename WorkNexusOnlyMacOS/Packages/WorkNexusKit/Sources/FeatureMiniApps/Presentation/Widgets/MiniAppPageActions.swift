import CoreUI
import SwiftUI

/// The buttons at the end of the browser bar: the cookie import, the saved passwords, "copy link" (the page's address) and
/// "open in browser". While the bar is folded away they are in the tab strip.
struct MiniAppPageActions: View {
    let app: MiniApp
    let browser: MiniAppBrowserModel
    let cookies: CookieImportModel
    let onOpenExternal: () -> Void

    var body: some View {
        MiniAppCookieButton(app: app, browser: browser, cookies: cookies)
        MiniAppPasswordButton(browser: browser)
        // A button per tab: its "Copied!" is about that tab's page.
        if let url = browser.webAddress { CopyLinkButton(url: url, outlined: false).id(browser.id) }
        AppIconButton("safari", help: appString("miniAppOpenInBrowser", "Open in browser"), action: onOpenExternal)
    }
}
