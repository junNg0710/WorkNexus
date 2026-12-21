import CoreGraphics

/// Where a sideways drag of the fitted picture in the viewer leads once let go.
/// Ported from: lib/features/chat/presentation/widgets/chat_image_swipe.dart
enum ChatImageSwipe: Equatable {
    case previous, stay, next

    /// Past this share of the picture area's width, a drag goes to the next or previous image.
    static let share: CGFloat = 0.2
    /// A release this fast (points a second) goes there however short the drag was.
    static let flingSpeed: CGFloat = 700
    /// How much of the drag shows past the first or last image: a little give, so it is felt there is nothing more.
    static let edgeGive: CGFloat = 0.25

    /// The image a drag of `dx` (left is negative), let go at `velocity`, leads to in a picture area `width` wide: the
    /// next one leftwards, the previous one rightwards, when there is one.
    static func decide(dx: CGFloat, velocity: CGFloat, width: CGFloat, hasPrevious: Bool, hasNext: Bool) -> ChatImageSwipe {
        let toward: CGFloat
        if abs(velocity) >= flingSpeed {
            // Thrown back against the drag, the drag is undone.
            toward = dx == 0 || (dx < 0) == (velocity < 0) ? (velocity < 0 ? -1 : 1) : 0
        } else {
            toward = abs(dx) >= width * share ? (dx < 0 ? -1 : 1) : 0
        }
        if toward < 0 && hasNext { return .next }
        if toward > 0 && hasPrevious { return .previous }
        return .stay
    }

    /// How far the picture follows a drag of `dx`: all the way while there is an image that side, a little past the
    /// first or last.
    static func offset(_ dx: CGFloat, hasPrevious: Bool, hasNext: Bool) -> CGFloat {
        (dx < 0 ? hasNext : hasPrevious) ? dx : dx * edgeGive
    }
}
