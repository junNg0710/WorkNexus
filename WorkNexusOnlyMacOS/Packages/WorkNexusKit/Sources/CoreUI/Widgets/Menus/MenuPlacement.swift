/// Not in the Flutter app.
import AppKit

/// Where a menu opened from a button goes so that it stays whole on one screen, its shadow included.
///
/// The menu is drawn in a window wider than itself: on macOS 26 and later a glass window with 75 points of shadow on every
/// side (measured: a 134-point menu in a 284-point window). When that window reaches over the edge of its screen onto the
/// next one, AppKit moves it back - and with two screens side by side it moved it a whole screen too far (the screen's
/// origin taken off twice: from -215 to -2135, measured), off the pointer and partly off every screen, and the menu closed
/// on its own a moment later. A menu button near the right edge of a window on the left-hand screen did this every time.
/// So the menu is placed where AppKit has nothing to move: under the button when there is room, else over it, and pushed
/// in from any edge it would cross.
enum MenuPlacement {
    /// The shadow around a menu, on every side, that has to fit on the screen too.
    static let shadow: CGFloat = 75

    /// The top-left corner, in screen coordinates (y up), of a menu of `size` opened from `anchor` (the button's frame on
    /// the screen) on the screen with `frame` and `visible` area, `gap` below the button.
    static func topLeft(size: CGSize, under anchor: CGRect, gap: CGFloat, screen frame: CGRect, visible: CGRect) -> CGPoint {
        let room = frame.insetBy(dx: shadow, dy: shadow).intersection(visible)
        guard !room.isNull, room.width >= size.width, room.height >= size.height else {
            return CGPoint(x: anchor.minX, y: anchor.minY - gap)
        }
        var top = anchor.minY - gap
        // No room below the button: over it, if there is room there.
        if top - size.height < room.minY, anchor.maxY + gap + size.height <= room.maxY { top = anchor.maxY + gap + size.height }
        let x = min(max(anchor.minX, room.minX), room.maxX - size.width)
        let y = min(max(top, room.minY + size.height), room.maxY)
        return CGPoint(x: x, y: y)
    }

    /// The top-left corner of a menu of `size` opened at the screen point `point`, kept whole on that point's screen.
    @MainActor static func topLeft(size: CGSize, at point: CGPoint) -> CGPoint {
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(point) }) else { return point }
        return topLeft(size: size, under: CGRect(origin: point, size: .zero), gap: 0, screen: screen.frame, visible: screen.visibleFrame)
    }
}
