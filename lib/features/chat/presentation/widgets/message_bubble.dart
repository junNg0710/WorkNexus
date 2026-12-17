import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/entities/chat_message.dart';
import '../../domain/entities/chat_user.dart';
import '../../domain/usecases/build_reply_thread.dart';
import '../../domain/usecases/list_previewed_links.dart';
import '../providers/chat_providers.dart';
import 'bubble_tail.dart';
import 'chat_bubble_theme.dart';
import 'chat_labels.dart';
import 'chat_panels.dart';
import 'chat_style.dart';
import 'message_actions.dart';
import 'message_avatar_slot.dart';
import 'message_footer.dart';
import 'message_hover_actions.dart';
import 'message_later_time.dart';
import 'message_previews.dart';
import 'message_row.dart';
import 'message_send_state.dart';
import 'message_sender_name.dart';
import 'message_surface.dart';
import 'message_under_bubble.dart';
import 'outside_reply_quote.dart';
import 'reaction_picker.dart';
import 'reply_quote.dart';

/// One message, drawn the way the user's chat style draws it: bubble colours
/// and shape, tail, avatar size/shape/position, where the name, time and
/// reply quote go. Consecutive messages from one sender form a run.
class MessageBubble extends ConsumerWidget {
  const MessageBubble({
    super.key,
    required this.chat,
    required this.message,
    required this.users,
    required this.onOpenThread,
    required this.onReply,
    this.firstOfRun = true,
    this.lastOfRun = true,
    this.showSender = true,
    this.thread,
  });

  final ChatThreadKey chat;
  final ChatMessage message;
  final Map<int, ChatUser> users;
  final bool firstOfRun;
  final bool lastOfRun;

  /// Group chats show sender names; one-to-one chats do not.
  final bool showSender;

  /// Set when this message is the root of a reply thread.
  final ThreadSummary? thread;
  final void Function(int messageId) onOpenThread;
  final void Function(ChatMessage message) onReply;

  /// Any message can start a thread; a retracted one only shows its own.
  bool get _offersThread =>
      message.serverId != null &&
      (!message.deleted || message.replyToId != null || thread != null);

  /// Reply and open thread get buttons of their own.
  int get _ownButtons =>
      (message.serverId != null && !message.deleted ? 1 : 0) +
      (_offersThread ? 1 : 0);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final style = ChatStyle.watch(ref, context);
    final s = context.spacing;
    final mine = message.isMine;
    final ink = style.ink(mine: mine);
    final name = mine && !users.containsKey(message.senderId)
        ? AppL10n.of(context).chatYou
        : chatUserName(context, users, message.senderId);
    final headed = style.name == ChatNamePlacement.header;
    final timed = style.time == ChatTimePlacement.header;
    // A header of name and time stands over every run, own and in one-to-one
    // chats too, if only for the time.
    final showName = firstOfRun && (timed || headed || (!mine && showSender));
    final alignEnd = style.alignEnd(mine: mine);
    final overRow = showName && style.name == ChatNamePlacement.aboveRow;
    final nameText = MessageSenderName(
      accountId: chat.accountId,
      userId: message.senderId,
      // Own messages on their own side need no name, only the time; nor does
      // the other person in a style that names people in groups alone.
      name: timed && (mine ? !style.ownAvatar : !headed && !showSender)
          ? null
          : name,
      color: style.nameColor(message.senderId),
      labelSize: style.labelSize,
      time: timed ? message.sentAt : null,
      timeColor: style.palette.nameMeta ?? ink.meta,
      timeSize: style.metaSize,
      shadow: style.palette.nameShadow,
    );
    final sent = message.sendState == SendState.sent;
    final showFooter = switch (style.time) {
      _ when !sent => !style.stateUnder,
      ChatTimePlacement.belowContent => lastOfRun,
      ChatTimePlacement.insideEnd => true,
      ChatTimePlacement.separators || ChatTimePlacement.header => false,
    };
    final repliesInMeta = style.threadInMeta && message.serverId != null;
    final footer = showFooter
        ? MessageFooter(
            accountId: chat.accountId,
            message: message,
            tick: style.ticks && mine ? style.palette.outgoingTicks : null,
            replies: repliesInMeta ? thread?.count : null,
            onOpenReplies: () => onOpenThread(message.serverId!),
          )
        : null;
    final quote = message.replyToId != null && !message.deleted
        ? ReplyQuote(
            chat: chat,
            replyToId: message.replyToId!,
            users: users,
            onTap: () => jumpToChatMessage(ref, chat, message.replyToId!),
            senderColor: style.quoteInSenderColor && !mine
                ? style.nameColor
                : null,
          )
        : null;
    final media = quote == null && messageStandsBare(style, message);
    final links = const ListPreviewedLinks()(message);

    final hasSlot =
        (!mine || style.ownAvatar) && (showSender || style.avatarInDirectChats);
    final avatarVisible = style.avatarAt(first: firstOfRun, last: lastOfRun);
    // Media has no bubble to hold the name, so it goes above it in every
    // style.
    final nameAbove =
        showName &&
        !overRow &&
        (style.name != ChatNamePlacement.insideBubble || media);
    // Nothing over the bubble: a top tail points at the avatar's centre.
    final avatarLevel =
        hasSlot &&
        avatarVisible &&
        !nameAbove &&
        !(style.quote == ChatQuotePlacement.above && quote != null);

    // The tail belongs to the bubble that touches the avatar side.
    final tailed =
        style.tail != null &&
        !media &&
        switch (style.tail!) {
          // At the bottom: beside the avatar, unless a card comes between.
          BubbleTailKind.curlBottom => lastOfRun && links.isEmpty,
          // At the top: beside the avatar — on every message (WeChat) or
          // the run's first (TBChat).
          BubbleTailKind.triangleTop =>
            style.avatar == ChatAvatarPlacement.everyMessage || firstOfRun,
        };

    final gutter = messageGutter(style, alignEnd: alignEnd);
    final surface = MessageSurface(
      accountId: chat.accountId,
      message: message,
      style: style,
      bare: media,
      alignEnd: alignEnd,
      firstOfRun: firstOfRun,
      lastOfRun: lastOfRun,
      gutter: gutter,
      hung: links.isNotEmpty,
      tailed: tailed,
      tailTip: avatarLevel ? style.avatarSize / 2 : null,
      name: showName && style.name == ChatNamePlacement.insideBubble
          ? nameText
          : null,
      quote: style.quote == ChatQuotePlacement.inside ? quote : null,
      footer: footer,
    );

    // Over a run is its first message's time; this one tells its own.
    final later = style.runFromFirst && !firstOfRun && sent;
    final canReact = messageCanBeReactedTo(ref, message);
    final column = Column(
      crossAxisAlignment: alignEnd
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        if (nameAbove)
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: headed ? 0 : s.xs,
            ).copyWith(bottom: s.xs),
            child: nameText,
          ),
        if (style.quote == ChatQuotePlacement.above && quote != null)
          OutsideReplyQuote(
            style: style,
            padding: gutter.copyWith(bottom: s.xs),
            quote: quote,
          ),
        MessageHoverActions(
          alignEnd: alignEnd,
          buttons: _ownButtons,
          onReact: canReact
              ? (at) => reactToMessage(context, ref, message, anchor: at)
              : null,
          onLike: canReact ? () => likeMessage(context, ref, message) : null,
          actions: messageActions(
            context,
            ref,
            message,
            onReply,
            onOpenThread: _offersThread ? onOpenThread : null,
          ),
          below: [
            if (links.isNotEmpty)
              MessagePreviews(
                thread: chat,
                message: message,
                links: links,
                style: style,
                alignEnd: alignEnd,
                gutter: gutter,
              ),
            if (style.quote == ChatQuotePlacement.below && quote != null)
              OutsideReplyQuote(
                style: style,
                padding: gutter.copyWith(top: s.xs),
                quote: quote,
              ),
          ],
          child: ChatBubbleTheme(
            ink: ink,
            child: style.runFromFirst && !hasSlot
                ? MessageTimeTip(at: message.sentAt, on: later, child: surface)
                : surface,
          ),
        ),
        if (style.stateUnder && !sent)
          Padding(
            padding: gutter.copyWith(top: s.xs),
            child: MessageSendState(
              accountId: chat.accountId,
              message: message,
            ),
          ),
        Padding(
          padding: gutter,
          child: MessageUnderBubble(
            chat: chat,
            message: message,
            users: users,
            alignEnd: alignEnd,
            thread: style.threadInMeta ? null : thread,
            onOpenThread: onOpenThread,
          ),
        ),
      ],
    );

    final slot = MessageAvatarSlot(
      accountId: chat.accountId,
      senderId: message.senderId,
      name: name,
      users: users,
      style: style,
      visible: avatarVisible,
      instead: later
          ? MessageLaterTime(
              at: message.sentAt,
              lineHeight: style.oneLineHeight(context),
              color: style.palette.nameMeta ?? ink.meta,
              shadow: style.palette.nameShadow,
            )
          : null,
    );
    final row = MessageRow(
      avatar: hasSlot ? slot : null,
      alignEnd: alignEnd,
      style: style,
      top: firstOfRun ? style.groupGap : style.runGap,
      name: overRow ? nameText : null,
      child: column,
    );
    return style.runFromFirst && hasSlot ? MessagePointed(child: row) : row;
  }
}
