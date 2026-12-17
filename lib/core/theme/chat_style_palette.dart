import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'chat_backdrop.dart';
import 'chat_colors.dart';

/// Colour tokens of one chat style ([ChatAppearance]) in one brightness.
///
/// Each starts from the real app's colours (Telegram Desktop's palette and
/// night theme, WeChat's PC client, best matches for Zalo and ZenTao) and is
/// then tuned for WCAG contrast against its bubble: message text ≥ 7:1, and
/// times, links, sender names, quote headers and separator labels ≥ 4.5:1.
@immutable
class ChatStylePalette {
  const ChatStylePalette({
    required this.background,
    required this.incomingBubble,
    required this.incomingText,
    required this.incomingMeta,
    required this.incomingLink,
    required this.incomingQuoteBar,
    required this.outgoingBubble,
    required this.outgoingText,
    required this.outgoingMeta,
    required this.outgoingLink,
    required this.outgoingQuoteBar,
    required this.separatorText,
    this.incomingBorder,
    this.outgoingBorder,
    this.separatorFill,
    this.nameColors,
    this.nameMeta,
    this.nameShadow,
    this.outgoingTicks,
    this.quoteFill,
    this.outgoingQuoteFill,
    this.outsideQuoteFill,
    this.outsideQuoteText,
  });

  /// The default style follows the app theme: grey bubbles for the others, an
  /// accent tint for the user, quotes and link cards in the canvas colour.
  /// Over a light [backdrop] the others' bubbles turn white, as grey ones
  /// would look like holes in it. Secondary text is the theme's secondary
  /// (not tertiary) ink, which keeps ≥ 4.5:1 on the tinted own bubble.
  factory ChatStylePalette.fromTheme(
    AppColors c,
    ChatColors chat, {
    ChatBackdrop backdrop = ChatBackdrop.plain,
  }) {
    final light = chat.canvas.computeLuminance() > 0.5;
    // White bubbles on a light photo or colour; a dark theme's are its card
    // either way.
    final lifted = light && backdrop != ChatBackdrop.plain;
    return ChatStylePalette(
      background: chat.canvas,
      incomingBubble: lifted ? c.card : chat.incoming,
      incomingText: c.textPrimary,
      incomingMeta: c.textSecondary,
      incomingLink: chat.ink,
      incomingQuoteBar: chat.ink,
      // Opaque, so a wallpaper does not show through and shift its colour.
      outgoingBubble: chat.own,
      outgoingText: c.textPrimary,
      outgoingMeta: c.textSecondary,
      outgoingLink: chat.ink,
      outgoingQuoteBar: chat.ink,
      quoteFill: lifted ? chat.inset : chat.canvas,
      outgoingQuoteFill: chat.canvas,
      separatorText: c.textSecondary,
      nameColors: [_nameOn(c, backdrop)],
      nameMeta: metaOn(c, backdrop),
      nameShadow: shadowOn(c, backdrop),
    );
  }

  /// A time straight on the [backdrop].
  static Color metaOn(AppColors c, ChatBackdrop backdrop) => switch (backdrop) {
    ChatBackdrop.plain => c.textTertiary,
    ChatBackdrop.light => c.onColorInk,
    ChatBackdrop.dark => c.onScrim.withValues(alpha: 0.72),
    ChatBackdrop.photo => c.onScrim,
  };

  /// What sets such text off from a photo; null where it needs nothing.
  static Color? shadowOn(AppColors c, ChatBackdrop backdrop) =>
      backdrop == ChatBackdrop.photo ? c.scrim.withValues(alpha: 0.6) : null;

  /// A sender's name straight on the [backdrop].
  static Color _nameOn(AppColors c, ChatBackdrop backdrop) =>
      switch (backdrop) {
        ChatBackdrop.plain => c.textPrimary,
        ChatBackdrop.light => c.onColorInk,
        ChatBackdrop.dark || ChatBackdrop.photo => c.onScrim,
      };

  /// This palette with own bubbles in the app's accent [c] instead of the
  /// style's own colour: an accent tint over the incoming bubble with normal
  /// text, so contrast stays as in the theme.
  ChatStylePalette withPrimaryBubbles(AppColors c, {required bool dark}) {
    final tint = Color.alphaBlend(
      c.accent.withValues(alpha: dark ? 0.32 : 0.16),
      incomingBubble,
    );
    return ChatStylePalette(
      background: background,
      incomingBubble: incomingBubble,
      incomingText: incomingText,
      incomingMeta: incomingMeta,
      incomingLink: incomingLink,
      incomingQuoteBar: incomingQuoteBar,
      incomingBorder: incomingBorder,
      outgoingBubble: tint,
      outgoingText: incomingText,
      outgoingMeta: incomingMeta,
      outgoingLink: c.accent,
      outgoingQuoteBar: c.accent,
      outgoingBorder: outgoingBorder == null
          ? null
          : Color.alphaBlend(c.accent.withValues(alpha: 0.35), incomingBubble),
      outgoingTicks: outgoingTicks == null ? null : c.accent,
      separatorFill: separatorFill,
      separatorText: separatorText,
      nameColors: nameColors,
      nameMeta: nameMeta,
      nameShadow: nameShadow,
      quoteFill: quoteFill,
      // outgoingQuoteFill is left out: it suits the style's own bubble, not
      // the accent one.
      outsideQuoteFill: outsideQuoteFill,
      outsideQuoteText: outsideQuoteText,
    );
  }

  /// This palette on the one [background] the user picked for every style;
  /// [nameMeta] and [nameShadow] are for times set straight on it.
  ChatStylePalette withBackground(
    Color background, {
    Color? nameMeta,
    Color? nameShadow,
  }) => ChatStylePalette(
    background: background,
    incomingBubble: incomingBubble,
    incomingText: incomingText,
    incomingMeta: incomingMeta,
    incomingLink: incomingLink,
    incomingQuoteBar: incomingQuoteBar,
    outgoingBubble: outgoingBubble,
    outgoingText: outgoingText,
    outgoingMeta: outgoingMeta,
    outgoingLink: outgoingLink,
    outgoingQuoteBar: outgoingQuoteBar,
    separatorText: separatorText,
    incomingBorder: incomingBorder,
    outgoingBorder: outgoingBorder,
    separatorFill: separatorFill,
    nameColors: nameColors,
    nameMeta: nameMeta ?? this.nameMeta,
    nameShadow: nameShadow ?? this.nameShadow,
    outgoingTicks: outgoingTicks,
    quoteFill: quoteFill,
    outgoingQuoteFill: outgoingQuoteFill,
    outsideQuoteFill: outsideQuoteFill,
    outsideQuoteText: outsideQuoteText,
  );

  /// Chat area behind the messages.
  final Color background;

  final Color incomingBubble;
  final Color incomingText;

  /// Time and secondary text in incoming bubbles.
  final Color incomingMeta;
  final Color incomingLink;
  final Color incomingQuoteBar;
  final Color outgoingBubble;
  final Color outgoingText;
  final Color outgoingMeta;
  final Color outgoingLink;
  final Color outgoingQuoteBar;

  /// Bubble outlines (Zalo); null = no border.
  final Color? incomingBorder;
  final Color? outgoingBorder;

  /// Date/time separators: pill fill (null = plain text) and text colour.
  final Color? separatorFill;
  final Color separatorText;

  /// Per-sender name colours (Telegram); null = [incomingMeta].
  final List<Color>? nameColors;

  /// The time beside a name that stands on the backdrop rather than in a
  /// bubble; null = [incomingMeta]. [nameShadow] sets both off from a photo,
  /// whose colours under them are unknown.
  final Color? nameMeta;
  final Color? nameShadow;

  /// Sent ticks on outgoing bubbles (Telegram); null = none.
  final Color? outgoingTicks;

  /// Quote background; null = the quote bar colour at low opacity.
  final Color? quoteFill;

  /// Quote/card background in outgoing bubbles, when it differs from
  /// [quoteFill] (the default style: white on its tinted own bubbles).
  final Color? outgoingQuoteFill;

  /// A reply quote shown outside the bubble (WeChat): its box and
  /// text; null = the incoming bubble colour and [incomingMeta].
  final Color? outsideQuoteFill;
  final Color? outsideQuoteText;

  /// Quote/card background inside a dark or saturated bubble: a darker
  /// inset keeps light text readable (a light tint would wash it out).
  static const darkInset = Color(0x2E000000);

  static const telegramDay = ChatStylePalette(
    background: Color(0xFFA9C08E),
    incomingBubble: Color(0xFFFFFFFF),
    incomingText: Color(0xFF000000),
    incomingMeta: Color(0xFF677887),
    incomingLink: Color(0xFF147CB9),
    incomingQuoteBar: Color(0xFF1B71A3),
    outgoingBubble: Color(0xFFEFFDDE),
    outgoingText: Color(0xFF000000),
    outgoingMeta: Color(0xFF437F3E),
    outgoingLink: Color(0xFF378124),
    outgoingQuoteBar: Color(0xFF377430),
    outgoingTicks: Color(0xFF4AA140),
    // Near-opaque: the pill sits on whichever background the user picked.
    separatorFill: Color(0xF2405A33),
    separatorText: Color(0xFFFFFFFF),
    nameColors: [
      Color(0xFFC03D33),
      Color(0xFF3D8623),
      Color(0xFF9A6D04),
      Color(0xFF147CB9),
      Color(0xFF8544D6),
      Color(0xFFCD4073),
      Color(0xFF238194),
      Color(0xFFB85C18),
    ],
  );

  static const telegramNight = ChatStylePalette(
    background: Color(0xFF0B121B),
    incomingBubble: Color(0xFF1E2C3A),
    incomingText: Color(0xFFF5F5F5),
    incomingMeta: Color(0xFF8493A1),
    incomingLink: Color(0xFF70BAF5),
    incomingQuoteBar: Color(0xFF429BDB),
    outgoingBubble: Color(0xFF2B5278),
    outgoingText: Color(0xFFFFFFFF),
    outgoingMeta: Color(0xFFA8C5E1),
    outgoingLink: Color(0xFF83CAFF),
    outgoingQuoteBar: Color(0xFF65B9F4),
    outgoingTicks: Color(0xFF6BBFFF),
    separatorFill: Color(0xD5213040),
    separatorText: Color(0xFFFFFFFF),
    nameColors: [
      Color(0xFFFB6169),
      Color(0xFF85DE85),
      Color(0xFFF3BC5C),
      Color(0xFF65BDF3),
      Color(0xFFB48BF2),
      Color(0xFFFF5694),
      Color(0xFF62D4E3),
      Color(0xFFFAA357),
    ],
  );

  static const zaloLight = ChatStylePalette(
    background: Color(0xFFEEF0F3),
    incomingBubble: Color(0xFFFFFFFF),
    incomingText: Color(0xFF081C36),
    incomingMeta: Color(0xFF637894),
    incomingLink: Color(0xFF0068FF),
    incomingQuoteBar: Color(0xFF0065F7),
    incomingBorder: Color(0xFFD6DBE1),
    outgoingBubble: Color(0xFFD3E5FF),
    outgoingText: Color(0xFF081C36),
    outgoingMeta: Color(0xFF54677E),
    outgoingLink: Color(0xFF005CE2),
    outgoingQuoteBar: Color(0xFF0065F7),
    outgoingBorder: Color(0xFFA9C8F2),
    quoteFill: Color(0xFFF0F4FA),
    separatorFill: Color(0x99FFFFFF),
    separatorText: Color(0xFF5A6D86),
  );

  static const zaloDark = ChatStylePalette(
    background: Color(0xFF16191D),
    incomingBubble: Color(0xFF2A2E33),
    incomingText: Color(0xFFE3E5E8),
    incomingMeta: Color(0xFF8B97A6),
    incomingLink: Color(0xFF4D9BFF),
    incomingQuoteBar: Color(0xFF4D9BFF),
    incomingBorder: Color(0xFF353A40),
    outgoingBubble: Color(0xFF1B4A82),
    outgoingText: Color(0xFFF2F5F8),
    outgoingMeta: Color(0xFFA9C1E0),
    outgoingLink: Color(0xFF9CC8FF),
    outgoingQuoteBar: Color(0xFF9CC8FF),
    outgoingBorder: Color(0xFF245A99),
    separatorFill: Color(0xFF2A2E33),
    separatorText: Color(0xFFB8C2CE),
  );

  /// ZenTao's chat as its own client draws it: a pale blue bubble for own
  /// messages and a light grey one for the others, dark text, blue links.
  static const zentaoLight = ChatStylePalette(
    background: Color(0xFFFFFFFF),
    incomingBubble: Color(0xFFF0F1F3),
    incomingText: Color(0xFF1F2430),
    incomingMeta: Color(0xFF666E7A),
    incomingLink: Color(0xFF1558C8),
    incomingQuoteBar: Color(0xFF666E7A),
    outgoingBubble: Color(0xFFD9E8FF),
    outgoingText: Color(0xFF1F2430),
    outgoingMeta: Color(0xFF4F5B6D),
    outgoingLink: Color(0xFF1558C8),
    outgoingQuoteBar: Color(0xFF1558C8),
    separatorText: Color(0xFF5A6270),
    nameColors: [Color(0xFF1F2430)],
  );

  static const zentaoDark = ChatStylePalette(
    background: Color(0xFF000000),
    incomingBubble: Color(0xFF2A2E35),
    incomingText: Color(0xFFE6EBF2),
    incomingMeta: Color(0xFFA7B3C4),
    incomingLink: Color(0xFF8DB9FF),
    incomingQuoteBar: Color(0xFFA7B3C4),
    outgoingBubble: Color(0xFF1E3A5F),
    outgoingText: Color(0xFFE6EBF2),
    outgoingMeta: Color(0xFFB4C5DC),
    outgoingLink: Color(0xFF8DB9FF),
    outgoingQuoteBar: Color(0xFF8DB9FF),
    separatorText: Color(0xFFA7B3C4),
    nameColors: [Color(0xFFE6EBF2)],
  );

  static const wechatLight = ChatStylePalette(
    background: Color(0xFFE8E8E8),
    incomingBubble: Color(0xFFFFFFFF),
    incomingText: Color(0xFF191919),
    incomingMeta: Color(0xFF767676),
    incomingLink: Color(0xFF576B95),
    incomingQuoteBar: Color(0xFF576B95),
    outgoingBubble: Color(0xFFADD897),
    outgoingText: Color(0xFF0F170A),
    outgoingMeta: Color(0xFF3D5E2C),
    outgoingLink: Color(0xFF2F4F1F),
    outgoingQuoteBar: Color(0xFF2F4F1F),
    quoteFill: Color(0x0F000000),
    // A pale wash on the green own bubble: a dark tint turns it muddy.
    outgoingQuoteFill: Color(0x99FFFFFF),
    separatorText: Color(0xFF686868),
    outsideQuoteFill: Color(0xFFDADADA),
    outsideQuoteText: Color(0xFF4C4C4C),
  );

  static const wechatDark = ChatStylePalette(
    background: Color(0xFF111111),
    incomingBubble: Color(0xFF2C2C2C),
    incomingText: Color(0xFFD5D5D5),
    incomingMeta: Color(0xFF939393),
    incomingLink: Color(0xFF8294AC),
    incomingQuoteBar: Color(0xFF7E91AA),
    outgoingBubble: Color(0xFF37A169),
    outgoingText: Color(0xFF000000),
    outgoingMeta: Color(0xFF102E1E),
    outgoingLink: Color(0xFF0A2E1D),
    outgoingQuoteBar: Color(0xFF071F13),
    quoteFill: Color(0x14000000),
    outgoingQuoteFill: Color(0x4DFFFFFF),
    separatorText: Color(0xFF8C8C8C),
    outsideQuoteFill: Color(0xFF262626),
    outsideQuoteText: Color(0xFFB2B2B2),
  );

  /// The TBChat client's bubbles (tbchat_socialfi `PrimaryColorsApi.bubbleColor`
  /// / `otherSideBubbleColor`, a 6% black hairline): pale green own, white
  /// other; text black, secondary text black at 65% (made opaque); quote
  /// bars the app's green. Links use a darker green, which reads on both.
  static const tbchatLight = ChatStylePalette(
    background: Color(0xFFEAE6DF),
    incomingBubble: Color(0xFFFFFFFF),
    incomingText: Color(0xFF000000),
    incomingMeta: Color(0xFF595959),
    incomingLink: Color(0xFF0A7A3D),
    incomingQuoteBar: Color(0xFF0DCC61),
    outgoingBubble: Color(0xFFD4FDD1),
    outgoingText: Color(0xFF000000),
    outgoingMeta: Color(0xFF4A5949),
    outgoingLink: Color(0xFF0A7A3D),
    outgoingQuoteBar: Color(0xFF0DCC61),
    quoteFill: Color(0x0F000000),
    outgoingQuoteFill: Color(0x99FFFFFF),
    // Near-opaque: the pill sits on whichever background the user picked.
    separatorFill: Color(0xF2FFFFFF),
    incomingBorder: Color(0x0F000000),
    outgoingBorder: Color(0x0F000000),
    separatorText: Color(0xFF54656F),
    nameColors: [
      Color(0xFFC03D33),
      Color(0xFF1F8A4C),
      Color(0xFF9A6D04),
      Color(0xFF147CB9),
      Color(0xFF8544D6),
      Color(0xFFCD4073),
      Color(0xFF238194),
      Color(0xFFB85C18),
    ],
  );

  /// TBChat's dark bubbles: deep green own, slate other, a 12% white
  /// hairline; text white, secondary white at 65% (made opaque).
  static const tbchatDark = ChatStylePalette(
    background: Color(0xFF0B141A),
    incomingBubble: Color(0xFF182025),
    incomingText: Color(0xFFFFFFFF),
    incomingMeta: Color(0xFFAEB1B3),
    incomingLink: Color(0xFF5FE39A),
    incomingQuoteBar: Color(0xFF0DCC61),
    outgoingBubble: Color(0xFF004E35),
    outgoingText: Color(0xFFFFFFFF),
    outgoingMeta: Color(0xFFA6C1B8),
    outgoingLink: Color(0xFF7DEBB0),
    outgoingQuoteBar: Color(0xFF0DCC61),
    quoteFill: Color(0x14FFFFFF),
    outgoingQuoteFill: Color(0x33000000),
    separatorFill: Color(0xF2182229),
    incomingBorder: Color(0x1FFFFFFF),
    outgoingBorder: Color(0x1FFFFFFF),
    separatorText: Color(0xFFB4C0C6),
    nameColors: [
      Color(0xFFFF8A80),
      Color(0xFF7FDC9A),
      Color(0xFFF3BC5C),
      Color(0xFF65BDF3),
      Color(0xFFB9A0F5),
      Color(0xFFFF7FAE),
      Color(0xFF62D4E3),
      Color(0xFFFAA357),
    ],
  );
}
