import WebKit

/// Whether a mini app's pages match the app's light or dark look (`MiniAppLookCapability`) or keep their site's own.
public extension MiniAppsModel {
    func keepsOwnColors(_ id: String) -> Bool { ownColors.contains(id) }

    /// Acts at once on every page the app has open.
    func setKeepsOwnColors(_ id: String, _ on: Bool) {
        guard on != keepsOwnColors(id) else { return }
        if on { ownColors.insert(id) } else { ownColors.remove(id) }
        for tab in tabSets[id]?.tabs ?? [] {
            for web in [tab.parts?.web].compactMap({ $0 }) + tab.popups.map(\.web) { MiniAppLookCapability.setMatches(!on, in: web) }
        }
    }
}
