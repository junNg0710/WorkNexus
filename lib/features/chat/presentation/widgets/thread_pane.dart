import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/result.dart';
import '../../../../core/widgets/app_entrance.dart';
import '../../../../core/widgets/file_drop_target.dart';
import '../../../../core/widgets/privacy_mask.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/entities/chat_conversation.dart';
import '../../domain/entities/chat_user.dart';
import '../../domain/value_objects/chat_privacy_part.dart';
import '../providers/chat_ai_providers.dart';
import '../providers/chat_older_providers.dart';
import '../providers/chat_privacy_providers.dart';
import '../providers/chat_providers.dart';
import '../providers/chat_search_providers.dart';
import '../providers/chat_unread_providers.dart';
import '../providers/chat_work_providers.dart';
import 'chat_composer.dart';
import 'chat_draft_send.dart';
import 'chat_emoji_side_panel.dart';
import 'chat_faces_warmer.dart';
import 'chat_floating_video.dart';
import 'chat_group_scope.dart';
import 'chat_labels.dart';
import 'chat_layout.dart';
import 'chat_panels.dart';
import 'chat_read_only_bar.dart';
import 'chat_search_actions.dart';
import 'chat_search_keeper.dart';
import 'chat_search_panel.dart';
import 'chat_search_strip.dart';
import 'chat_side_panel.dart';
import 'chat_side_panel_host.dart';
import 'chat_snack.dart';
import 'chat_strip.dart';
import 'chat_text_scale.dart';
import 'chat_thread_header.dart';
import 'message_list.dart';
import 'messages_behind_input.dart';
import 'reply_thread_panel.dart';

/// Right pane: one open chat. Pulls the newest page and marks the chat read
/// when it opens (keyed per chat by the parent, so this runs on every switch).
class ThreadPane extends ConsumerStatefulWidget {
  const ThreadPane({super.key, required this.thread});

  final ChatThreadKey thread;

  @override
  ConsumerState<ThreadPane> createState() => _ThreadPaneState();
}

class _ThreadPaneState extends ConsumerState<ThreadPane> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _open());
  }

  Future<void> _open() async {
    final controller = ref.read(chatControllerProvider);
    final t = widget.thread;
    // What was unread before opening marks it read, for the AI catch-up.
    final unread = ref
        .read(chatConversationsProvider(t.accountId))
        .asData
        ?.value
        .where((c) => c.gid == t.chatGid)
        .firstOrNull
        ?.unreadCount;
    if (unread != null) {
      ref.read(chatUnreadOnOpenProvider(t).notifier).state = unread;
    }
    // Membership may have changed since it was kept.
    ref
      ..invalidate(chatMembersProvider(t))
      ..invalidate(chatMemberCountProvider(t));
    final refreshed = await controller.refresh(t.accountId, t.chatGid);
    if (refreshed case Err(:final failure)) {
      if (mounted) showChatFailure(context, failure);
      return;
    }
    if (mounted) {
      await ref.read(chatFirstUnreadProvider(t).notifier).find(unread ?? 0);
    }
    await controller.markRead(t.accountId, t.chatGid);
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.thread;
    // This chat alone (it compares by value): a message in any other chat of
    // the account re-emits the list but must not rebuild the open pane.
    final chat = ref.watch(
      chatConversationsProvider(t.accountId).select(
        (chats) =>
            chats.asData?.value.where((c) => c.gid == t.chatGid).firstOrNull,
      ),
    );
    final users =
        ref.watch(chatUsersProvider(t.accountId)).asData?.value ??
        const <int, ChatUser>{};
    final openThread = ref.watch(openReplyThreadProvider(t));
    final sidePanel = effectiveSidePanel(
      ref,
      t,
      infoRoom: ChatLayoutScope.of(context).infoRoom,
    );
    final pinned = chat?.pinnedMessageIds ?? const <int>[];
    final search = ref.watch(
      chatThreadSearchProvider(
        t,
      ).select((s) => (isOpen: s.isOpen, showsList: s.showsList)),
    );
    // Files dropped on the message history go out at once; dropped on the
    // input they wait there (see ChatComposer). The targets must not overlap:
    // desktop_drop hands a drop to every target under the pointer.
    final canSend = ref.watch(chatCanSendProvider(t));
    // Kept for as long as the chat is open, whatever shows beside or over it:
    // the kind of work picked, and whether its first message was reached.
    ref
      ..listen(chatWorkKindProvider(t), (_, _) {})
      ..listen(chatHasOlderProvider(t), (_, _) {});
    // Both drop areas show their hints while files hover over either.
    // Pointing anywhere on the chat above the input shows all of it while
    // it is hidden. Not the input: the user types there, and focus shows
    // nothing either (the search field keeps it while typing).
    final messages = FileDropZones(
      child: Column(
        children: [
          Expanded(
            child: PrivacyRevealRegion(
              revealOnFocus: false,
              child: Column(
                children: [
                  ChatThreadHeader(thread: t, chat: chat, users: users),
                  if (chat != null && chat.type == ChatType.group)
                    ChatFacesWarmer(thread: t, chat: chat, users: users),
                  if (search.isOpen) ChatSearchKeeper(thread: t),
                  // The results have the search's own bar; only out of sight
                  // do they need one here, and one bar is enough.
                  if (search.isOpen &&
                      (openThread != null || !search.showsList))
                    ChatSearchStrip(thread: t)
                  else
                    ChatStrip(thread: t, pinnedIds: pinned, users: users),
                  Expanded(
                    // Sits over the persistent background while messages load
                    // and scroll.
                    child: FileDropTarget(
                      enabled: canSend,
                      hint: AppL10n.of(context).dropFilesToSend,
                      onDrop: (files) =>
                          sendChatDraft(context, ref, thread: t, files: files),
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          // Only the messages fade in as a chat opens: the
                          // header, input and side panel look alike from chat
                          // to chat, and fading them reads as a flicker.
                          MessagesBehindInput(
                            child: AppEntrance(
                              key: ValueKey(t),
                              child: ChatTextScale(
                                child: MessageList(
                                  // The background is reused across chats; the
                                  // list is not.
                                  key: ValueKey(t),
                                  thread: t,
                                  showSenders: chat?.type != ChatType.one2one,
                                ),
                              ),
                            ),
                          ),
                          // A video scrolled out of view plays on over the list.
                          Positioned.fill(child: ChatFloatingVideo(thread: t)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (canSend)
            ChatTextScale(
              child: ChatComposer(
                thread: t,
                hint: chat == null
                    ? null
                    : chat.isMyCloud
                    ? AppL10n.of(context).chatComposerNote
                    : AppL10n.of(context).chatComposerTo(
                        // No reveal on hover here: it is only a hint.
                        ref.watch(
                              chatPrivacyHiddenProvider(
                                ChatPrivacyPart.identity,
                              ),
                            )
                            ? kPrivacyMaskText
                            : chatTitle(context, chat, users),
                      ),
              ),
            )
          else
            ChatReadOnlyBar(adminsOnly: chat?.committers.trim() == r'$ADMINS'),
        ],
      ),
    );
    final Widget? panel = openThread != null
        ? ChatTextScale(
            child: ReplyThreadPanel(
              key: ValueKey('thread-$openThread'),
              chat: t,
              rootId: openThread,
              chatName: chat == null ? '' : chatTitle(context, chat, users),
            ),
          )
        : search.isOpen
        ? search.showsList
              ? ChatSearchPanel(thread: t, users: users)
              : null
        : chat == null || sidePanel == null
        ? null
        : sidePanel == ChatSidePanel.emoji
        ? ChatEmojiSidePanel(thread: t)
        : ChatSidePanelTabs(
            thread: t,
            chat: chat,
            users: users,
            tab: sidePanel,
          );
    return ChatGroupScope(
      group: chat?.type == ChatType.group,
      child: ChatSidePanelHost(
        messages: messages,
        panel: panel,
        onDismiss: () => openThread != null
            ? ref.read(openReplyThreadProvider(t).notifier).state = null
            : search.isOpen
            ? putSearchAway(context, ref, t)
            : closeChatSidePanel(ref, t),
      ),
    );
  }
}
