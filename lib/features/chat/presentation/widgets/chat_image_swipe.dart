/// Where a sideways drag of the fitted picture leads once let go.
enum ChatImageSwipe { previous, stay, next }

/// Past this share of the picture area's width, a drag goes to the next
/// or previous image.
const double kChatImageSwipeShare = 0.2;

/// A release this fast (logical pixels a second) goes there however short
/// the drag was.
const double kChatImageFlingSpeed = 700;

/// How much of the drag shows past the first or last image: a little give,
/// so it is felt there is nothing more.
const double kChatImageEdgeGive = 0.25;

/// The image a drag of [dx] (left is negative), let go at [velocity], leads
/// to in a picture area [width] wide: the next one leftwards, the previous
/// one rightwards, when there is one ([hasPrevious], [hasNext]).
ChatImageSwipe decideChatImageSwipe({
  required double dx,
  required double velocity,
  required double width,
  required bool hasPrevious,
  required bool hasNext,
}) {
  final double toward;
  if (velocity.abs() >= kChatImageFlingSpeed) {
    // Thrown back against the drag, the drag is undone.
    toward = dx == 0 || dx.sign == velocity.sign ? velocity.sign : 0;
  } else {
    toward = dx.abs() >= width * kChatImageSwipeShare ? dx.sign : 0;
  }
  if (toward < 0 && hasNext) return ChatImageSwipe.next;
  if (toward > 0 && hasPrevious) return ChatImageSwipe.previous;
  return ChatImageSwipe.stay;
}

/// How far the picture follows a drag of [dx]: all the way while there is
/// an image that side, a little past the first or last.
double chatImageDragOffset(
  double dx, {
  required bool hasPrevious,
  required bool hasNext,
}) {
  final open = dx < 0 ? hasNext : hasPrevious;
  return open ? dx : dx * kChatImageEdgeGive;
}
