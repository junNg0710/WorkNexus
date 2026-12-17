import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../domain/entities/chat_message.dart';
import '../../domain/entities/chat_user.dart';
import '../../domain/usecases/list_previewed_links.dart';
import '../providers/chat_providers.dart';
import 'chat_bubble_theme.dart';
import 'chat_panels.dart';
import 'chat_style.dart';
import 'message_actions.dart';
import 'message_hover_actions.dart';
import 'message_previews.dart';
import 'message_send_state.dart';
import 'message_surface.dart';
import 'reaction_chips.dart';
import 'reaction_picker.dart';
import 'reply_quote.dart';

/// What a message of a thread says: the bubble the user's chat style gives it
/// (without its tail), the previews of its links and reactions. Its actions are in the
/// right-click menu; [beside] is what shows next to it when pointed at.
class ReplyThreadBubble extends ConsumerWidget {
  const ReplyThreadBubble({
    super.key,
    required this.chat,
    required this.message,
    required this.users,
    required this.rootId,
    required this.alignEnd,
    this.beside,
  });

  final ChatThreadKey chat;
  final ChatMessage message;
  final Map<int, ChatUser> users;
  final int rootId;
  final bool alignEnd;
  final Widget? beside;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.spacing;
    final style = ChatStyle.watch(ref, context);
    final side = alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start;
    // Not to the thread's first message, which is right above: a reply to
    // another reply says which.
    final answered = message.replyToId;
    final quote = answered != null && answered != rootId && !message.deleted
        ? ReplyQuote(
            chat: chat,
            replyToId: answered,
            users: users,
            onTap: () => jumpFromPanel(context, ref, chat, answered),
          )
        : null;
    final links = const ListPreviewedLinks()(message);
    return Column(
      crossAxisAlignment: side,
      children: [
        MessageHoverActions(
          alignEnd: alignEnd,
          bar: false,
          beside: beside,
          onReact: messageCanBeReactedTo(ref, message)
              ? (at) => reactToMessage(context, ref, message, anchor: at)
              : null,
          actions: messageActions(
            context,
            ref,
            message,
            (m) => replyFromPanel(context, ref, m),
          ),
          below: [
            if (links.isNotEmpty)
              MessagePreviews(
                thread: chat,
                message: message,
                links: links,
                style: style,
                alignEnd: alignEnd,
                onWallpaper: false,
              ),
          ],
          child: ChatBubbleTheme(
            ink: style.ink(mine: message.isMine),
            child: MessageSurface(
              accountId: chat.accountId,
              message: message,
              style: style,
              bare: quote == null && messageStandsBare(style, message),
              alignEnd: alignEnd,
              firstOfRun: true,
              lastOfRun: true,
              gutter: EdgeInsets.zero,
              hung: links.isNotEmpty,
              quote: quote,
            ),
          ),
        ),
        if (message.sendState != SendState.sent)
          Padding(
            padding: EdgeInsets.only(top: s.xs),
            child: MessageSendState(
              accountId: chat.accountId,
              message: message,
            ),
          ),
        ReactionChips(
          chat: chat,
          message: message,
          users: users,
          alignEnd: alignEnd,
        ),
      ],
    );
  }
}
