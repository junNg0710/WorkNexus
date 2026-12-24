import 'package:flutter/painting.dart';

import '../../../../core/theme/chat_style_palette.dart';
import 'chat_bubble_theme.dart';
import 'chat_style.dart';

/// The ink a [ChatStyle] gives what stands in and around its bubbles.
extension ChatStyleInk on ChatStyle {
  /// Lines on the chat background and on cards like others' bubbles.
  Color get line => palette.incomingText.withValues(alpha: kChatLineAlpha);

  /// Colour for a sender's name.
  Color nameColor(int senderId) {
    final colors = palette.nameColors;
    if (colors == null || colors.isEmpty) return palette.incomingMeta;
    return colors[senderId % colors.length];
  }

  Color bubbleFill({required bool mine}) =>
      mine ? palette.outgoingBubble : palette.incomingBubble;

  Color? bubbleBorder({required bool mine}) =>
      mine ? palette.outgoingBorder : palette.incomingBorder;

  /// Ink for content inside a bubble.
  ChatBubbleInk ink({required bool mine}) {
    final p = palette;
    final bar = mine ? p.outgoingQuoteBar : p.incomingQuoteBar;
    final text = mine ? p.outgoingText : p.incomingText;
    // Light ink on a dark or saturated bubble (night themes) needs a
    // stronger tint for quotes and tiles to read as a separate area; dark
    // ink on a pale bubble needs only a hint.
    final strong =
        Color.alphaBlend(
          bubbleFill(mine: mine),
          p.background,
        ).computeLuminance() <
        0.2;
    final quoteFill =
        (mine ? p.outgoingQuoteFill : null) ??
        p.quoteFill ??
        (strong ? ChatStylePalette.darkInset : bar.withValues(alpha: 0.12));
    return ChatBubbleInk(
      text: text,
      meta: mine ? p.outgoingMeta : p.incomingMeta,
      link: mine ? p.outgoingLink : p.incomingLink,
      quoteBar: bar,
      quoteFill: quoteFill,
      quoteSurface: Color.alphaBlend(
        quoteFill,
        Color.alphaBlend(bubbleFill(mine: mine), p.background),
      ),
      tileFill: text.withValues(alpha: strong ? 0.16 : 0.06),
      fontSize: fontSize,
      labelSize: labelSize,
      metaSize: metaSize,
      emojiSize: emojiSize,
      quoteHasBar: !cardsOutside,
      mediaLine: line,
      cardRadius: cardRadius,
      blockRadius: blockRadius,
    );
  }

  /// Ink for a reply quote drawn outside the bubble, on the chat background
  /// (Messenger above, WeChat below): a muted grey box, not the app accent,
  /// so it reads as context rather than as a message of its own.
  ChatBubbleInk outsideQuoteInk() {
    final p = palette;
    final text = p.outsideQuoteText ?? p.incomingMeta;
    return ChatBubbleInk(
      text: text,
      meta: text,
      link: p.incomingLink,
      quoteBar: text,
      quoteFill: p.outsideQuoteFill ?? p.incomingBubble,
      quoteSurface: Color.alphaBlend(
        p.outsideQuoteFill ?? p.incomingBubble,
        p.background,
      ),
      tileFill: text.withValues(alpha: 0.06),
      fontSize: fontSize,
      mediaLine: line,
      cardRadius: cardRadius,
      blockRadius: blockRadius,
    );
  }
}
