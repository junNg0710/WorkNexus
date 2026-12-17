import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/settings/app_settings.dart';
import '../../../../core/settings/chat_appearance.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/chat_backdrop.dart';
import '../../../../core/theme/chat_colors.dart';
import '../../../../core/theme/chat_style_palette.dart';
import '../providers/wallpaper_providers.dart';
import 'bubble_tail.dart';
import 'chat_avatar.dart';
import 'chat_style_placements.dart';
import 'chat_style_specs.dart';
import 'chat_wallpaper.dart';

export 'chat_style_ink.dart';
export 'chat_style_placements.dart';

/// Line height of message text, as a share of its size.
const double kChatLineHeight = 1.45;

/// Layout metrics and colours of one [ChatAppearance], modelled on the real
/// apps (Telegram from its open-source palette and styles).
class ChatStyle {
  const ChatStyle({
    required this.palette,
    this.backdrop = ChatBackdrop.plain,
    required this.avatar,
    required this.avatarShape,
    required this.avatarSize,
    required this.ownAvatar,
    required this.avatarInDirectChats,
    required this.name,
    required this.time,
    required this.quote,
    required this.separator,
    required this.separatorGap,
    required this.radius,
    required this.joinRadius,
    this.cardRadius,
    this.blockRadius,
    required this.tail,
    required this.padding,
    required this.maxWidth,
    double? wideWidth,
    required this.runGap,
    required this.groupGap,
    required this.fontSize,
    required this.ticks,
    this.labelSize,
    this.metaSize,
    this.threadInMeta = false,
    this.quoteInSenderColor = false,
    this.ownOnLeft = false,
    this.cardsOutside = false,
    this.stateUnder = false,
    this.runFromFirst = false,
    this.previewFill,
    this.emojiSize = 60,
  }) : wideWidth = wideWidth ?? maxWidth * 1.5;

  /// The style the user picked, rebuilt when it or its colours change.
  static ChatStyle watch(WidgetRef ref, BuildContext context) {
    final (appearance, primary) = ref.watch(
      appSettingsProvider.select(
        (s) => (s.chatAppearance, s.chatPrimaryBubbles),
      ),
    );
    final theme = Theme.of(context);
    final backdrop = ref.watch(
      shownChatWallpaperProvider.select(
        (w) => chatBackdropOf(w, theme.brightness),
      ),
    );
    // One instance per theme: every bubble asks on every build, and the
    // message list reuses a row's widget only while its style is identical.
    final styles = _byTheme[theme] ??= {};
    return styles[(appearance, primary, backdrop)] ??= ChatStyle.of(
      appearance,
      context,
      primaryBubbles: primary,
      backdrop: backdrop,
    );
  }

  /// [watch]'s styles, kept with the [ThemeData] they were made from (a
  /// style reads nothing else from the context) and gone with it.
  static final _byTheme =
      Expando<Map<(ChatAppearance, bool, ChatBackdrop), ChatStyle>>(
        'chatStyles',
      );

  /// [primaryBubbles] gives the messenger styles' own bubbles the app's
  /// accent (the default style already follows the theme). [backdrop] is what
  /// the messages stand on, which the default style adapts to.
  factory ChatStyle.of(
    ChatAppearance appearance,
    BuildContext context, {
    bool primaryBubbles = false,
    ChatBackdrop backdrop = ChatBackdrop.plain,
  }) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    // The background is shared by every style (the chat wallpaper setting):
    // a style only shapes and colours bubbles, avatars and separators.
    final spec = chatStyleSpec(
      appearance,
      context,
      dark: dark,
      backdrop: backdrop,
    );
    final style = spec.withPalette(
      spec.palette.withBackground(context.chatColors.canvas),
      backdrop: backdrop,
    );
    if (!primaryBubbles || appearance == ChatAppearance.worknexus) {
      return style;
    }
    return style.withPalette(
      style.palette.withPrimaryBubbles(context.colors, dark: dark),
    );
  }

  /// This style with other colours (e.g. own bubbles in the accent).
  ChatStyle withPalette(ChatStylePalette palette, {ChatBackdrop? backdrop}) =>
      ChatStyle(
        palette: palette,
        backdrop: backdrop ?? this.backdrop,
        avatar: avatar,
        avatarShape: avatarShape,
        avatarSize: avatarSize,
        ownAvatar: ownAvatar,
        avatarInDirectChats: avatarInDirectChats,
        name: name,
        time: time,
        quote: quote,
        separator: separator,
        separatorGap: separatorGap,
        radius: radius,
        joinRadius: joinRadius,
        cardRadius: cardRadius,
        blockRadius: blockRadius,
        tail: tail,
        padding: padding,
        maxWidth: maxWidth,
        wideWidth: wideWidth,
        runGap: runGap,
        groupGap: groupGap,
        fontSize: fontSize,
        ticks: ticks,
        labelSize: labelSize,
        metaSize: metaSize,
        threadInMeta: threadInMeta,
        quoteInSenderColor: quoteInSenderColor,
        ownOnLeft: ownOnLeft,
        cardsOutside: cardsOutside,
        stateUnder: stateUnder,
        runFromFirst: runFromFirst,
        previewFill: previewFill,
        emojiSize: emojiSize,
      );

  final ChatStylePalette palette;

  /// What the messages stand on.
  final ChatBackdrop backdrop;
  final ChatAvatarPlacement avatar;
  final ChatAvatarShape avatarShape;
  final double avatarSize;

  /// Own messages also get an avatar (on the right).
  final bool ownAvatar;

  /// Show avatars in one-to-one chats too (Telegram hides them).
  final bool avatarInDirectChats;
  final ChatNamePlacement name;
  final ChatTimePlacement time;
  final ChatQuotePlacement quote;
  final ChatSeparatorStyle separator;

  /// Pause after which a centered time separator is shown (null = never).
  final Duration? separatorGap;

  /// Bubble corner radius, and the radius where bubbles of a run touch.
  final double radius;
  final double joinRadius;

  /// Corners of what stands by itself (a picture, a link's preview), and of
  /// the blocks in a bubble (a quote, code); null for those of the app's
  /// corner setting.
  final double? cardRadius;
  final double? blockRadius;
  final BubbleTailKind? tail;
  final EdgeInsets padding;
  final double maxWidth;

  /// [maxWidth] for code and Markdown, so code lines and tables wrap less.
  final double wideWidth;

  /// Vertical space between bubbles of one run, and between runs.
  final double runGap;
  final double groupGap;

  /// Message text size.
  final double fontSize;

  /// Show a sent tick after the time of own messages.
  final bool ticks;

  /// Size of the sender name and reply quote inside a bubble; null keeps the
  /// caption ramp. Telegram sets them at the message size.
  final double? labelSize;

  /// Size of the time; null keeps the caption ramp.
  final double? metaSize;

  /// A thread root shows its reply count beside the time (Telegram) instead
  /// of a chip of repliers under the bubble.
  final bool threadInMeta;

  /// A reply quote in an incoming bubble takes the quoted sender's name
  /// colour for its bar, tint and name (Telegram).
  final bool quoteInSenderColor;

  /// Own messages sit on the left with the others', their avatar before them
  /// (ZenTao); otherwise they are on the right.
  final bool ownOnLeft;

  /// A file is a card of its own (the default style). Otherwise it is inside
  /// the bubble. Ticket cards stand under it in every style.
  final bool cardsOutside;

  /// A message not sent yet says so in a pill under it, rather than where its
  /// time goes in the bubble.
  final bool stateUnder;

  /// A run ends five minutes after its first message, so the one time over it
  /// holds for all of it, and a later message tells its own while pointed at;
  /// otherwise after five minutes of quiet.
  final bool runFromFirst;

  /// The fill of the previews under a message, which then take the inks of
  /// others' bubbles; null for the app's own cards.
  final Color? previewFill;

  /// Size of a message that is just an emoji.
  final double emojiSize;

  /// How tall a bubble with one line of text is.
  double oneLineHeight(BuildContext context) =>
      padding.vertical +
      MediaQuery.textScalerOf(context).scale(fontSize) * kChatLineHeight;

  /// Whether the [first] or [last] message of a run has its avatar beside it.
  bool avatarAt({required bool first, required bool last}) => switch (avatar) {
    ChatAvatarPlacement.firstOfRun => first,
    ChatAvatarPlacement.lastOfRun => last,
    ChatAvatarPlacement.everyMessage => true,
  };

  /// Whether a message lines up with the right edge.
  bool alignEnd({required bool mine}) => mine && !ownOnLeft;

  /// Bubble corners for its place in a run: corners where bubbles of a run
  /// touch use [joinRadius]; the tail corner is square so the tail joins, and
  /// both bottom ones where previews are [hung] on it.
  BorderRadius corners({
    required bool mine,
    required bool firstOfRun,
    required bool lastOfRun,
    required bool withTail,
    bool hung = false,
  }) {
    final big = Radius.circular(radius);
    final join = Radius.circular(joinRadius);
    Radius corner({required bool top, required bool senderSide}) {
      if (hung && !top) return Radius.zero;
      if (!senderSide) return big;
      if (withTail) {
        if (tail == BubbleTailKind.curlBottom && !top) return Radius.zero;
      }
      final edge = top ? firstOfRun : lastOfRun;
      return edge ? big : join;
    }

    return BorderRadius.only(
      topLeft: corner(top: true, senderSide: !mine),
      bottomLeft: corner(top: false, senderSide: !mine),
      topRight: corner(top: true, senderSide: mine),
      bottomRight: corner(top: false, senderSide: mine),
    );
  }
}
