import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_icon_button.dart';
import '../../../../core/widgets/app_state_view.dart';
import '../../../../core/widgets/inline_status.dart';
import '../../../../core/widgets/privacy_mask.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/entities/chat_message.dart';
import '../../domain/entities/chat_user.dart';
import '../../domain/usecases/build_reply_thread.dart';
import '../../domain/usecases/find_run_starts.dart';
import '../../domain/value_objects/chat_privacy_part.dart';
import '../providers/chat_providers.dart';
import 'chat_panels.dart';
import 'chat_privacy_mask.dart';
import 'chat_side_panel_frame.dart';
import 'message_text_selection.dart';
import 'reply_thread_message.dart';
import 'reply_thread_root.dart';

/// A reply thread in the side panel's place: the message it starts from, then
/// every reply to it (and to its replies), each on its sender's side as in
/// the chat. Read only: a reply is written in the chat itself, which the
/// header's button starts.
class ReplyThreadPanel extends ConsumerWidget {
  const ReplyThreadPanel({
    super.key,
    required this.chat,
    required this.rootId,
    required this.chatName,
  });

  final ChatThreadKey chat;
  final int rootId;

  /// The chat's title; empty until it is known.
  final String chatName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppL10n.of(context);
    final users =
        ref.watch(chatUsersProvider(chat.accountId)).asData?.value ??
        const <int, ChatUser>{};
    final rootAsync = ref.watch(
      chatMessageByIdProvider((chat: chat, serverId: rootId)),
    );
    final root = rootAsync.value;
    final replies = const BuildReplyThread()(
      rootId,
      ref.watch(chatRepliesProvider(chat)).asData?.value ??
          const <ChatMessage>[],
      reactions: ref.watch(chatReactionsOnProvider),
    ).replies;
    final runStarts = const FindRunStarts()(replies, fromFirst: false);
    final side = chatPanelPadding(context);
    final reply = root == null || root.deleted
        ? null
        : () => replyFromPanel(context, ref, root);

    return ChatSidePanelFrame(
      title: l.chatThread,
      subtitle: ChatPrivacyText(
        chatName,
        part: ChatPrivacyPart.identity,
        style: context.typography.bodySm.copyWith(
          color: context.colors.textSecondary,
        ),
      ),
      backTooltip: l.chatThreadBack,
      // Back to whatever tab the panel was on (or none, over the messages).
      onBack: () =>
          ref.read(openReplyThreadProvider(chat).notifier).state = null,
      action: reply == null
          ? null
          : AppIconButton(
              icon: LucideIcons.reply300,
              tooltip: l.chatReplyInChat,
              onPressed: reply,
            ),
      // Pointing anywhere on the thread shows all of it.
      child: PrivacyRevealRegion(
        // Message text selectable as in the chat (see
        // `MessageSelectionScope`); a right-click opens its menu.
        child: SelectionArea(
          contextMenuBuilder: noMessageSelectionMenu,
          child: CustomScrollView(
            slivers: [
              MessageSelectionScope(
                child: SliverMainAxisGroup(
                  slivers: [
                    SliverToBoxAdapter(
                      child: root != null
                          ? ReplyThreadRoot(
                              chat: chat,
                              message: root,
                              users: users,
                              rootId: rootId,
                            )
                          : Padding(
                              padding: side,
                              child: rootAsync.isLoading
                                  ? const AppInlineSpinner()
                                  : AppInlineNote(
                                      text: rootAsync.hasError
                                          ? l.stateLoadFailedTitle
                                          : l.chatReplyMissing,
                                      isError: rootAsync.hasError,
                                    ),
                            ),
                    ),
                    if (replies.isNotEmpty)
                      SliverPadding(
                        padding: side.copyWith(top: context.spacing.xl2),
                        sliver: SliverList.list(
                          children: [
                            Text(
                              l.chatReplies(replies.length),
                              style: context.typography.bodySm.copyWith(
                                color: context.colors.textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            for (final (i, reply) in replies.indexed)
                              ReplyThreadMessage(
                                key: ValueKey(reply.gid),
                                chat: chat,
                                message: reply,
                                users: users,
                                rootId: rootId,
                                firstOfRun: runStarts.contains(reply.gid),
                                lastOfRun:
                                    i == replies.length - 1 ||
                                    runStarts.contains(replies[i + 1].gid),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              if (replies.isEmpty && reply != null)
                SliverPadding(
                  padding: EdgeInsets.all(context.spacing.xl5),
                  sliver: SliverToBoxAdapter(
                    child: AppStateView.empty(
                      icon: LucideIcons.messagesSquare300,
                      title: l.chatThreadNoReplies,
                      message: l.chatThreadNoRepliesHint,
                      action: AppButton.filled(
                        size: AppButtonSize.small,
                        icon: LucideIcons.reply300,
                        onPressed: reply,
                        child: Text(l.chatReplyInChat),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
