import Foundation

/// What a tab's context menu does to the tabs around it.
extension MiniAppTabsModel {
    /// Opens the page of tab `id` once more, right after it and in front; nil at the limit or when it is no web page.
    @discardableResult
    func duplicate(_ id: MiniAppBrowserModel.ID) -> MiniAppBrowserModel? {
        guard let at = tabs.firstIndex(where: { $0.id == id }), let url = tabs[at].webAddress else { return nil }
        return newTab(url: url, at: at + 1)
    }

    /// Whether there are tabs after `id`.
    func hasTabsAfter(_ id: MiniAppBrowserModel.ID) -> Bool { tabs.contains { $0.id == id } && tabs.last?.id != id }

    /// Closes every tab but `id`, which comes to the front.
    func closeOthers(_ id: MiniAppBrowserModel.ID) {
        guard tabs.contains(where: { $0.id == id }) else { return }
        close(tabs.filter { $0.id != id }, leaving: id)
    }

    /// Closes the tabs after `id`; when the one in front is among them, `id` takes its place.
    func closeAfter(_ id: MiniAppBrowserModel.ID) {
        guard let at = tabs.firstIndex(where: { $0.id == id }) else { return }
        close(Array(tabs[(at + 1)...]), leaving: id)
    }

    /// `id` comes to the front before the one in front closes, so no tab in between loads its page only to be closed. The
    /// last goes first: brought back one by one, each finds its place again.
    private func close(_ gone: [MiniAppBrowserModel], leaving id: MiniAppBrowserModel.ID) {
        if gone.contains(where: { $0.id == selectedId }) { select(id) }
        gone.reversed().forEach { close($0.id) }
    }
}
