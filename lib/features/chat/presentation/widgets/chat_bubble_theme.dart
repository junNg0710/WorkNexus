import 'package:flutter/widgets.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/chat_colors.dart';

/// How strong a line in a message's own ink is (round a picture or a ticket):
/// seen on any bubble, picture and wallpaper without standing out.
const double kChatLineAlpha = 0.24;

/// Ink for the content of one bubble. Chat styles colour bubbles their own
/// way (Telegram's green outgoing bubble, ZenTao's pale blue one, …), so text,
/// time, links and quotes inside must follow the bubble, not the app theme.
class ChatBubbleInk {
  const ChatBubbleInk({
    required this.text,
    required this.meta,
    required this.link,
    required this.quoteBar,
    required this.quoteFill,
    required this.tileFill,
    required this.mediaLine,
    Color? quoteSurface,
    this.fontSize = 13,
    this.labelSize,
    this.metaSize,
    this.emojiSize = 60,
    this.quoteHasBar = true,
    this.cardRadius,
    this.blockRadius,
  }) : quoteSurface = quoteSurface ?? quoteFill;

  /// The app theme's ink, for content outside any styled bubble.
  factory ChatBubbleInk.fromTheme(BuildContext context) {
    final c = context.colors;
    return ChatBubbleInk(
      text: c.textPrimary,
      meta: c.textSecondary,
      link: context.chatColors.ink,
      quoteBar: context.chatColors.ink,
      quoteFill: context.chatColors.inset,
      tileFill: context.chatColors.inset,
      mediaLine: c.textPrimary.withValues(alpha: kChatLineAlpha),
    );
  }

  final Color text;

  /// Time, sizes, secondary lines.
  final Color meta;

  /// Links and mentions.
  final Color link;

  /// Reply quote: the bar on its left edge and its background.
  final Color quoteBar;
  final Color quoteFill;

  /// What a quote or link card actually shows as its background: [quoteFill]
  /// blended over the bubble and the chat background (opaque), for checking
  /// that coloured text on it stays readable.
  final Color quoteSurface;

  /// Background of icon tiles (link and file cards) inside the bubble.
  final Color tileFill;

  /// Pointer-hover tint for the cards inside the bubble (quotes, link cards):
  /// the bubble's own ink at low alpha, the in-bubble twin of
  /// `AppColors.hoverFill`, so it reads on every chat style's bubble colour.
  Color get hoverFill => text.withValues(alpha: 0.06);

  /// Message text size of the active chat style.
  final double fontSize;

  /// Sender name / reply quote size, and time size; null keeps the caption
  /// ramp (see `ChatStyle.labelSize`, `ChatStyle.metaSize`).
  final double? labelSize;
  final double? metaSize;

  /// Size of a message that is just an emoji.
  final double emojiSize;

  /// Reply quotes carry a bar on their left edge; without one they are just a
  /// block with the sender's name in colour.
  final bool quoteHasBar;

  /// The line round a picture or video.
  final Color mediaLine;

  /// Corners of a picture or video, and of the blocks in a bubble (a quote,
  /// code); null for those of the app's corner setting.
  final double? cardRadius;
  final double? blockRadius;
}

/// Provides [ChatBubbleInk] to a bubble's content.
class ChatBubbleTheme extends InheritedWidget {
  const ChatBubbleTheme({super.key, required this.ink, required super.child});

  final ChatBubbleInk ink;

  static ChatBubbleInk of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ChatBubbleTheme>()?.ink ??
      ChatBubbleInk.fromTheme(context);

  @override
  bool updateShouldNotify(ChatBubbleTheme oldWidget) => oldWidget.ink != ink;
}
