/// Not in the Flutter app.
import CoreDomain
import Foundation

/// The button over the bottom of the list shows while the list is away from its newest message (`away`, from the scroll
/// geometry). Once it stayed with the newest message in view after it was pressed (2026-12-04, not reproduced in a demo):
/// when the list comes to rest with its end on screen and the button still up, the button goes, and the log says what
/// the list reported, to find out why.
@MainActor
enum LatestButtonCheck {
    static func settle(_ model: MessageTimelineModel, metrics: ThreadScrollMetrics, endInView: Bool, after what: String) {
        guard model.away, endInView, !model.window.isAround else { return }
        Diagnostics.info("chat", "The jump-to-latest button was up with the newest message in view, after \(what): "
                         + "content \(metrics.contentHeight) pt, room \(metrics.containerHeight) pt, at end \(metrics.atEnd), "
                         + "away \(metrics.away); it is hidden")
        model.away = false
    }
}
