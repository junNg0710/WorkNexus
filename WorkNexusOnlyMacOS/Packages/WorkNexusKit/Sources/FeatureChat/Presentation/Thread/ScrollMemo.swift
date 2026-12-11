/// Not in the Flutter app.
import Foundation

/// Where the message list was last said to be scrolled, in a plain reference so updating it does not redraw the list.
final class ScrollMemo {
    var metrics = ThreadScrollMetrics()
}

/// The ids of the rows on screen, in a plain reference so changing them does not redraw the list.
final class VisibleRows { var ids: Set<String> = [] }
