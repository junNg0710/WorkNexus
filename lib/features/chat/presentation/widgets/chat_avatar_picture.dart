import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

/// The photo in an avatar; [fallback] (the initials) until it is there, or
/// when it cannot be had.
class ChatAvatarPicture extends StatelessWidget {
  const ChatAvatarPicture({
    super.key,
    required this.url,
    required this.diameter,
    required this.fallback,
  });

  final String url;
  final double diameter;
  final Widget fallback;

  /// Decoded about as large as it is drawn: the source is a full photo, and a
  /// chat shows dozens of these. In steps, so that the list, the messages and
  /// the panel, each a little different in size, share one decoded picture:
  /// one seen in any of them shows at once in the others.
  static const _step = 96;

  static int _decodeWidth(BuildContext context, double diameter) =>
      (diameter * MediaQuery.devicePixelRatioOf(context) / _step).ceil() *
      _step;

  /// Reads the photo at [url] ahead of an avatar [diameter] wide, which then
  /// shows it from its first frame.
  static Future<void> warm(BuildContext context, String url, double diameter) =>
      precacheImage(
        ResizeImage.resizeIfNeeded(
          _decodeWidth(context, diameter),
          null,
          CachedNetworkImageProvider(url),
        ),
        context,
        // The avatar falls back to initials by itself.
        onError: (_, _) {},
      );

  @override
  // A GIF avatar plays: each of its frames repaints only itself, not
  // everything up to the screen's own boundary (a header's avatar repainted
  // the whole window ~30 times a second).
  Widget build(BuildContext context) => RepaintBoundary(
    child: CachedNetworkImage(
      imageUrl: url,
      fit: BoxFit.cover,
      memCacheWidth: _decodeWidth(context, diameter),
      // A photo read from the disk is there in a few frames. The default
      // second-long cross-fade from the initials made every avatar blink each
      // time a panel opened.
      fadeInDuration: Duration.zero,
      fadeOutDuration: Duration.zero,
      placeholder: (_, _) => fallback,
      errorWidget: (_, _, _) => fallback,
    ),
  );
}
