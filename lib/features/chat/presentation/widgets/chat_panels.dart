import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/result.dart';
import '../../../../core/navigation/navigation_providers.dart';
import '../../domain/entities/chat_message.dart';
import '../providers/chat_info_panel_providers.dart';
import '../providers/chat_providers.dart';
import '../providers/chat_search_providers.dart';
import 'chat_layout.dart';
import 'chat_snack.dart';

/// Opens the reply thread that [messageId] belongs to beside chat [chat].
void openReplyThread(WidgetRef ref, ChatThreadKey chat, int messageId) {
  final replies = ref.read(chatRepliesProvider(chat)).asData?.value ?? const [];
  ref.read(openReplyThreadProvider(chat).notifier).state = ref
      .read(chatControllerProvider)
      .threadRootOf(messageId, replies);
  // One panel beside the chat at a time.
  ref.read(chatSidePanelProvider(chat).notifier).state = null;
}

/// Scrolls chat [chat]'s message list to [messageId] (loading older pages
/// as needed) and highlights it.
void jumpToChatMessage(WidgetRef ref, ChatThreadKey chat, int messageId) {
  // Through null, so tapping the same quote again jumps again.
  ref.read(chatJumpRequestProvider(chat).notifier)
    ..state = null
    ..state = messageId;
}

/// Shows chat [chatGid] of [accountId] in the chat view and, given
/// [serverId], scrolls to that message (loading older pages if need be) and
/// highlights it once the chat shows.
void openChatAt(
  WidgetRef ref, {
  required String accountId,
  required String chatGid,
  int? serverId,
}) {
  ref.read(appNavProvider.notifier).selectChat();
  ref.read(pickedChatAccountProvider.notifier).state = accountId;
  ref.read(selectedChatGidProvider(accountId).notifier).state = chatGid;
  if (serverId != null) {
    jumpToChatMessage(ref, (accountId: accountId, chatGid: chatGid), serverId);
  }
}

/// Whether the side panel rests beside the chat: there is room for it
/// ([infoRoom]) and the user has not hidden it. Rebuilds on a change.
bool _watchDocked(WidgetRef ref, {required bool infoRoom}) =>
    infoRoom && (ref.watch(chatInfoPanelVisibleProvider).value ?? true);

/// [_watchDocked] for callbacks.
bool _readDocked(WidgetRef ref, {required bool infoRoom}) =>
    infoRoom && (ref.read(chatInfoPanelVisibleProvider).value ?? true);

/// The panel shown beside chat [chat]: the one the user opened there, else
/// the tab last picked in any chat while the panel rests beside it.
ChatSidePanel? effectiveSidePanel(
  WidgetRef ref,
  ChatThreadKey chat, {
  required bool infoRoom,
}) =>
    ref.watch(chatSidePanelProvider(chat)) ??
    (_watchDocked(ref, infoRoom: infoRoom)
        ? ref.watch(chatPanelTabProvider)
        : null);

/// Whether a panel (a tab, a reply thread or the results of a search) is on
/// screen for chat [chat].
bool watchChatPanelShown(
  WidgetRef ref,
  ChatThreadKey chat, {
  required bool infoRoom,
}) {
  if (ref.watch(openReplyThreadProvider(chat)) != null) return true;
  final search = ref.watch(chatThreadSearchProvider(chat));
  return search.isOpen
      ? search.showsList
      : effectiveSidePanel(ref, chat, infoRoom: infoRoom) != null;
}

/// Shows the side panel of chat [chat] or hides it. With room the choice is
/// remembered; without, the panel slides over the messages for the moment,
/// leaving the remembered choice as it was. While the chat is searched the
/// results are the panel, and only they come and go.
Future<Result<void>> toggleChatPanel(
  WidgetRef ref,
  ChatThreadKey chat, {
  required bool infoRoom,
}) async {
  final panel = ref.read(chatSidePanelProvider(chat).notifier);
  final thread = ref.read(openReplyThreadProvider(chat).notifier);
  final search = ref.read(chatThreadSearchProvider(chat));
  if (search.isOpen) {
    ref
        .read(chatThreadSearchProvider(chat).notifier)
        .showList(shown: thread.state == null && search.isListAway);
    thread.state = null;
    return const Ok(null);
  }
  final shown =
      thread.state != null ||
      panel.state != null ||
      _readDocked(ref, infoRoom: infoRoom);
  thread.state = null;
  panel.state = shown || infoRoom ? null : ref.read(chatPanelTabProvider);
  if (!infoRoom) return const Ok(null);
  return ref.read(chatInfoPanelVisibleProvider.notifier).setVisible(!shown);
}

/// Opens [panel] beside chat [chat] (closing a reply thread and a search),
/// leaving it open when it already is. A tab is also the one other chats open on.
void openChatSidePanel(WidgetRef ref, ChatThreadKey chat, ChatSidePanel panel) {
  if (panel.isTab) ref.read(chatPanelTabProvider.notifier).state = panel;
  ref.read(chatSidePanelProvider(chat).notifier).state = panel;
  ref.read(openReplyThreadProvider(chat).notifier).state = null;
  ref.read(chatThreadSearchProvider(chat).notifier).close();
}

/// Opens [panel] beside chat [chat], or closes it when the user opened it
/// there (a resting panel goes back to its tab).
void toggleChatSidePanel(
  WidgetRef ref,
  ChatThreadKey chat,
  ChatSidePanel panel,
) {
  // Under the results of a search it is not seen: not open to the user.
  final open =
      ref.read(chatSidePanelProvider(chat)) == panel &&
      !ref.read(chatThreadSearchProvider(chat)).isOpen;
  if (open) return closeChatSidePanel(ref, chat);
  openChatSidePanel(ref, chat, panel);
}

/// Closes the panel beside chat [chat] (a resting one stays).
void closeChatSidePanel(WidgetRef ref, ChatThreadKey chat) =>
    ref.read(chatSidePanelProvider(chat).notifier).state = null;

/// Switches the chat view to the one-to-one chat with [userId] (created on
/// the server if it does not exist yet).
Future<void> openDirectChatWith(
  BuildContext context,
  WidgetRef ref, {
  required String accountId,
  required int userId,
}) async {
  final result = await ref
      .read(chatControllerProvider)
      .openDirectChat(accountId, userId);
  if (!context.mounted) return;
  switch (result) {
    case Ok(:final value):
      ref.read(appNavProvider.notifier).selectChat();
      ref.read(pickedChatAccountProvider.notifier).state = accountId;
      ref.read(selectedChatGidProvider(accountId).notifier).state = value;
    case Err(:final failure):
      showChatFailure(context, failure);
  }
}

/// Goes to [messageId] in the chat from a panel beside it. Slid over the
/// messages, the panel would hide the one gone to: it makes way.
void jumpFromPanel(
  BuildContext context,
  WidgetRef ref,
  ChatThreadKey chat,
  int messageId,
) {
  _uncoverChat(context, ref, chat);
  jumpToChatMessage(ref, chat, messageId);
}

/// Starts a reply to [message] in the chat's own box from a panel beside it.
void replyFromPanel(BuildContext context, WidgetRef ref, ChatMessage message) {
  final chat = (accountId: message.accountId, chatGid: message.chatGid);
  _uncoverChat(context, ref, chat);
  ref.read(chatReplyDraftProvider(chat).notifier).state = message;
}

/// Closes what is beside the chat where it lies over the messages.
void _uncoverChat(BuildContext context, WidgetRef ref, ChatThreadKey chat) {
  if (ChatLayoutScope.of(context).infoRoom) return;
  ref.read(openReplyThreadProvider(chat).notifier).state = null;
  closeChatSidePanel(ref, chat);
  // A search goes on without its list.
  if (ref.read(chatThreadSearchProvider(chat)).isOpen) {
    ref.read(chatThreadSearchProvider(chat).notifier).showList(shown: false);
  }
}
