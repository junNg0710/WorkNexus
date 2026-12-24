import 'package:flutter/material.dart';

import '../../../../core/settings/chat_appearance.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/chat_backdrop.dart';
import '../../../../core/theme/chat_colors.dart';
import '../../../../core/theme/chat_preview_colors.dart';
import '../../../../core/theme/chat_style_palette.dart';
import 'bubble_tail.dart';
import 'chat_avatar.dart';
import 'chat_style.dart';

/// Layout metrics and colours of each [ChatAppearance], modelled on the real
/// apps (Telegram from its open-source palette and styles).
ChatStyle chatStyleSpec(
  ChatAppearance appearance,
  BuildContext context, {
  required bool dark,
  ChatBackdrop backdrop = ChatBackdrop.plain,
}) {
  final r = context.radii;
  return switch (appearance) {
    ChatAppearance.worknexus => ChatStyle(
      palette: ChatStylePalette.fromTheme(
        context.colors,
        context.chatColors,
        backdrop: backdrop,
      ),
      avatar: ChatAvatarPlacement.firstOfRun,
      avatarShape: ChatAvatarShape.circle,
      avatarSize: 32,
      ownAvatar: false,
      avatarInDirectChats: true,
      name: ChatNamePlacement.header,
      time: ChatTimePlacement.header,
      quote: ChatQuotePlacement.inside,
      separator: ChatSeparatorStyle.plain,
      separatorGap: null,
      radius: r.bubble,
      joinRadius: r.bubbleJoin,
      tail: null,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      maxWidth: 680,
      wideWidth: 840,
      runGap: 4,
      groupGap: 16,
      fontSize: 14,
      ticks: false,
      stateUnder: true,
      runFromFirst: true,
      labelSize: 12.5,
      metaSize: 11.5,
      cardsOutside: true,
      emojiSize: 30,
    ),
    ChatAppearance.telegram => ChatStyle(
      palette: dark
          ? ChatStylePalette.telegramNight
          : ChatStylePalette.telegramDay,
      avatar: ChatAvatarPlacement.lastOfRun,
      avatarShape: ChatAvatarShape.circle,
      avatarSize: 33,
      ownAvatar: false,
      avatarInDirectChats: false,
      name: ChatNamePlacement.insideBubble,
      time: ChatTimePlacement.insideEnd,
      quote: ChatQuotePlacement.inside,
      separator: ChatSeparatorStyle.pill,
      separatorGap: null,
      radius: 16,
      joinRadius: 6,
      tail: BubbleTailKind.curlBottom,
      padding: const EdgeInsets.fromLTRB(12, 7, 12, 7),
      maxWidth: 480,
      runGap: 3,
      groupGap: 10,
      fontSize: 14,
      ticks: true,
      labelSize: 14,
      metaSize: 12.5,
      threadInMeta: true,
      quoteInSenderColor: true,
    ),
    ChatAppearance.zalo => ChatStyle(
      palette: dark ? ChatStylePalette.zaloDark : ChatStylePalette.zaloLight,
      avatar: ChatAvatarPlacement.firstOfRun,
      avatarShape: ChatAvatarShape.circle,
      avatarSize: 40,
      ownAvatar: false,
      avatarInDirectChats: true,
      name: ChatNamePlacement.insideBubble,
      time: ChatTimePlacement.belowContent,
      quote: ChatQuotePlacement.inside,
      separator: ChatSeparatorStyle.pill,
      separatorGap: null,
      radius: 8,
      joinRadius: 8,
      tail: null,
      padding: const EdgeInsets.all(12),
      maxWidth: 600,
      runGap: 4,
      groupGap: 14,
      fontSize: 14.5,
      ticks: false,
    ),
    ChatAppearance.zentao => ChatStyle(
      palette: dark
          ? ChatStylePalette.zentaoDark
          : ChatStylePalette.zentaoLight,
      avatar: ChatAvatarPlacement.firstOfRun,
      avatarShape: ChatAvatarShape.circle,
      avatarSize: 30,
      ownAvatar: true,
      avatarInDirectChats: true,
      name: ChatNamePlacement.header,
      time: ChatTimePlacement.header,
      quote: ChatQuotePlacement.inside,
      separator: ChatSeparatorStyle.plain,
      separatorGap: null,
      radius: 4,
      joinRadius: 4,
      tail: null,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      maxWidth: 560,
      runGap: 6,
      groupGap: 16,
      fontSize: 14,
      ticks: false,
      ownOnLeft: true,
    ),
    ChatAppearance.wechat => ChatStyle(
      palette: dark
          ? ChatStylePalette.wechatDark
          : ChatStylePalette.wechatLight,
      avatar: ChatAvatarPlacement.everyMessage,
      avatarShape: ChatAvatarShape.roundedSquare,
      avatarSize: 36,
      ownAvatar: true,
      avatarInDirectChats: true,
      name: ChatNamePlacement.aboveBubble,
      time: ChatTimePlacement.separators,
      quote: ChatQuotePlacement.below,
      separator: ChatSeparatorStyle.plain,
      separatorGap: const Duration(minutes: 5),
      radius: 4,
      joinRadius: 4,
      tail: BubbleTailKind.triangleTop,
      padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
      maxWidth: 520,
      runGap: 16,
      groupGap: 16,
      fontSize: 14,
      ticks: false,
    ),
    ChatAppearance.tbchat => ChatStyle(
      palette:
          (dark ? ChatStylePalette.tbchatDark : ChatStylePalette.tbchatLight)
              .withBackground(
                context.chatColors.canvas,
                nameMeta: ChatStylePalette.metaOn(context.colors, backdrop),
                nameShadow: ChatStylePalette.shadowOn(context.colors, backdrop),
              ),
      avatar: ChatAvatarPlacement.firstOfRun,
      avatarShape: ChatAvatarShape.circle,
      avatarSize: 40,
      ownAvatar: false,
      avatarInDirectChats: false,
      name: ChatNamePlacement.aboveRow,
      time: ChatTimePlacement.header,
      quote: ChatQuotePlacement.inside,
      separator: ChatSeparatorStyle.pill,
      separatorGap: null,
      // The same corner on bubbles, pictures and ticket cards.
      radius: 8,
      joinRadius: 8,
      cardRadius: 8,
      blockRadius: 6,
      // TBChat points a small triangle near the top at the avatar, with
      // every corner rounded (not Telegram's curl at the bottom).
      tail: BubbleTailKind.triangleTop,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      maxWidth: 560,
      runGap: 4,
      groupGap: 16,
      fontSize: 15,
      ticks: false,
      stateUnder: true,
      runFromFirst: true,
      previewFill: dark
          ? ChatPreviewColors.tbchatDark
          : ChatPreviewColors.tbchatLight,
    ),
  };
}
