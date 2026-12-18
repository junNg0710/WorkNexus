import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_icon_button.dart';
import '../../../../core/widgets/inline_status.dart';
import '../../../../core/widgets/privacy_mask.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/entities/chat_message.dart';
import '../../domain/entities/chat_user.dart';
import '../../domain/usecases/build_reply_thread.dart';
import '../providers/chat_providers.dart';
import 'chat_message_card.dart';
import 'chat_panels.dart';
import 'chat_side_panel_frame.dart';
import 'message_body.dart';
import 'message_bubble.dart';
import 'message_text_selection.dart';

/// Width of the thread panel beside the chat.
const double _kThreadPanelWidth = 380;

/// A reply thread beside the chat: the root message, every reply to it (and
/// to its replies), and a composer that replies to the root.
class ReplyThreadPanel extends ConsumerWidget {
  const ReplyThreadPanel({super.key, required this.chat, required this.rootId});

  final ChatThreadKey chat;
  final int rootId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l = AppL10n.of(context);
    final users =
        ref.watch(chatUsersProvider(chat.accountId)).asData?.value ??
        const <int, ChatUser>{};
    final rootAsync = ref.watch(
      chatMessageByIdProvider((chat: chat, serverId: rootId)),
    );
    final root = rootAsync.value;
    final allReplies =
        ref.watch(chatRepliesProvider(chat)).asData?.value ??
        const <ChatMessage>[];
    final replies = const BuildReplyThread()(
      rootId,
      allReplies,
      reactions: ref.watch(chatReactionsOnProvider),
    ).replies;
    void close() {
      ref.read(openReplyThreadProvider(chat).notifier).state = null;
      ref
              .read(
                chatReplyDraftProvider((chat: chat, inThread: true)).notifier,
              )
              .state =
          null;
    }

    // The panel has no composer: a reply is written in the chat's own.
    void reply(ChatMessage message) =>
        ref
                .read(
                  chatReplyDraftProvider((
                    chat: chat,
                    inThread: false,
                  )).notifier,
                )
                .state =
            message;

    return ChatSidePanelFrame(
      width: _kThreadPanelWidth,
      title: l.chatThread,
      closeTooltip: l.chatCloseThread,
      onClose: close,
      child: Column(
        children: [
          Expanded(
            // Pointing anywhere on the thread shows all of it.
            child: PrivacyRevealRegion(
              // Message text selectable as in the chat (see
              // `MessageSelectionScope`); a right-click opens its menu.
              child: SelectionArea(
                contextMenuBuilder: noMessageSelectionMenu,
                child: CustomScrollView(
                  slivers: [
                    MessageSelectionScope(
                      child: SliverPadding(
                        padding: EdgeInsets.all(context.spacing.xl3),
                        sliver: SliverList.list(
                          children: [
                            if (root == null && rootAsync.isLoading)
                              const AppInlineSpinner()
                            else if (root == null && rootAsync.hasError)
                              AppInlineNote(
                                text: l.stateLoadFailedTitle,
                                isError: true,
                              )
                            else if (root == null)
                              AppInlineNote(text: l.chatReplyMissing)
                            else
                              ChatMessageCard(
                                message: root,
                                users: users,
                                label: l.chatThread,
                                labelIcon: LucideIcons.messagesSquare300,
                                body: MessageBody(
                                  accountId: chat.accountId,
                                  message: root,
                                ),
                                onViewOriginal: () =>
                                    jumpToChatMessage(ref, chat, rootId),
                                trailing: AppIconButton(
                                  icon: LucideIcons.reply300,
                                  tooltip: l.chatReply,
                                  size: AppIconButtonSize.small,
                                  onPressed: () => reply(root),
                                ),
                              ),
                            if (replies.isNotEmpty) ...[
                              Padding(
                                padding: EdgeInsets.symmetric(
                                  vertical: context.spacing.lg,
                                ),
                                child: Text(
                                  l.chatReplies(replies.length),
                                  style: context.typography.captionStrong
                                      .copyWith(color: c.textSecondary),
                                ),
                              ),
                              // Replies to replies keep their quote so the chain is clear.
                              for (final r in replies)
                                MessageBubble(
                                  key: ValueKey(r.gid),
                                  chat: chat,
                                  message: r,
                                  users: users,
                                  showQuote: r.replyToId != rootId,
                                  onOpenThread: (_) {},
                                  onReply: reply,
                                ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
