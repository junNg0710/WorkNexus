import AppKit
import CoreUI
import SwiftUI

/// The context menu of a mini app's tab: the page (reload, duplicate), its link (copy, open in the browser) and the tabs
/// (bring the last closed one back, close this one, the others, those after it).
struct MiniAppTabMenu: View {
    @Environment(\.toasts) private var toasts
    let app: MiniApp
    let tabs: MiniAppTabsModel
    let tab: MiniAppBrowserModel

    var body: some View {
        let url = tab.webAddress
        Button(appString("miniAppNewTab", "New tab")) { tabs.newTab(url: app.url) }.disabled(!tabs.canOpenTab)
        Button(appString("miniAppDuplicateTab", "Duplicate tab")) { tabs.duplicate(tab.id) }.disabled(!tabs.canOpenTab || url == nil)
        Button(appString("miniAppReload", "Reload")) { tab.reload() }.disabled(!tab.activated)
        Divider()
        Group {
            Button(appString("copyLink", "Copy link")) { copy(url, appString("linkCopied", "Copied!")) }
            Button(appString("copyMarkdownLink", "Copy Markdown link")) {
                copy(url.map { MiniAppTabCopy.markdownLink(title: tab.title, url: $0) }, appString("markdownLinkCopied", "Markdown link copied"))
            }
            Button(appString("miniAppOpenInBrowser", "Open in browser")) { if let url { openExternally(url) } }
        }
        .disabled(url == nil)
        Button(appString("copyTitle", "Copy title")) { copy(tab.title, appString("titleCopied", "Title copied")) }.disabled(tab.title.isEmpty)
        Divider()
        Button(appString("miniAppReopenTab", "Reopen closed tab")) { tabs.reopenClosed() }.disabled(tabs.closed.isEmpty || !tabs.canOpenTab)
        Divider()
        Button(appString("miniAppCloseTab", "Close tab")) { tabs.close(tab.id) }.disabled(!tabs.canCloseTab)
        Button(appString("miniAppCloseOtherTabs", "Close other tabs")) { tabs.closeOthers(tab.id) }.disabled(!tabs.canCloseTab)
        Button(appString("miniAppCloseTabsAfter", "Close tabs to the right")) { tabs.closeAfter(tab.id) }.disabled(!tabs.hasTabsAfter(tab.id))
    }

    private func copy(_ text: String?, _ done: String) {
        guard let text else { return }
        NSPasteboard.general.clearContents(); NSPasteboard.general.setString(text, forType: .string)
        toasts?.show(done)
    }
}
