import 'package:flutter/widgets.dart';

/// Widest landscape (width ÷ height) that [coverDecodeWidth] keeps sharp.
///
/// Only the width can be capped without knowing the source's shape (capping
/// both distorts it), so it is capped at this many times the drawn side: a
/// source up to 2:1 still has its short side at the drawn size, and anything
/// taller than wide is sharp whatever its shape.
const kCoverDecodeMaxAspect = 2;

/// Pixel width to decode a picture of unknown shape drawn with `BoxFit.cover`
/// into a square of [side] logical pixels, so a photo (an avatar can be
/// thousands of pixels wide) is not decoded — and held on the GPU — at its
/// full size for a few dozen pixels on screen.
int coverDecodeWidth(BuildContext context, double side) =>
    coverDecodeWidthFor(side, MediaQuery.devicePixelRatioOf(context));

/// [coverDecodeWidth] for a known [devicePixelRatio].
int coverDecodeWidthFor(double side, double devicePixelRatio) =>
    (side * devicePixelRatio * kCoverDecodeMaxAspect).ceil();

/// [image] decoded to fit within [box] physical pixels, keeping its shape and
/// never scaled up: for an image drawn with `BoxFit.contain` / `scaleDown`
/// no larger than [box], what shows is unchanged while a big source is not
/// decoded at its full size.
ImageProvider fitDecode(ImageProvider image, Size box) => ResizeImage(
  image,
  width: box.width.ceil(),
  height: box.height.ceil(),
  policy: ResizeImagePolicy.fit,
);

/// The physical size of the display [context] is shown on: the most an
/// image can be drawn at, and stable while the window is resized (a
/// layout-sized decode would re-decode on every frame of a resize).
Size displayPixels(BuildContext context) => View.of(context).display.size;
