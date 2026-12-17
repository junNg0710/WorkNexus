import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../../../app/di/service_locator.dart';
import '../../../../core/di/providers.dart';
import '../../../../core/domain/entities/account.dart';
import '../../../../core/domain/value_objects/provider_type.dart';
import '../../../../core/error/result.dart';
import '../../../../core/platform/app_icon_badge.dart';
import '../../../../core/platform/desktop_notifier.dart';
import '../../../../core/settings/app_settings.dart';
import '../../domain/entities/chat_conversation.dart';
import '../../domain/entities/chat_message.dart';
import '../../domain/entities/chat_user.dart';
import '../../domain/entities/link_preview.dart';
import '../../domain/entities/message_reaction.dart';
import '../../domain/repositories/chat_repository.dart';
import '../../domain/repositories/link_preview_repository.dart';
import '../../domain/usecases/build_reply_thread.dart';
import '../../domain/usecases/count_badge_unread.dart';
import '../../domain/usecases/count_online_members.dart';
import '../../domain/usecases/count_unread_chats.dart';
import '../../domain/usecases/load_link_preview.dart';
import '../../domain/value_objects/chat_connection_status.dart';
import '../../domain/value_objects/chat_list_tab.dart';
import '../../domain/value_objects/message_content.dart';
import 'chat_controller.dart';
import 'chat_message_window.dart';

export 'chat_message_window.dart';

/// One open thread: which account, which chat.
typedef ChatThreadKey = ({String accountId, String chatGid});

final chatRepositoryProvider = Provider<ChatRepository>(
  (ref) => getIt<ChatRepository>(),
);

/// OS notifications for new messages.
final desktopNotifierProvider = Provider<DesktopNotifier>(
  (ref) => getIt<DesktopNotifier>(),
);

/// The unread count on the app's icon.
final appIconBadgeProvider = Provider<AppIconBadge>(
  (ref) => getIt<AppIconBadge>(),
);

/// Whether the OS lets the app show notifications; null where unknown.
/// Invalidate to check again (e.g. when the app comes back to the front).
final chatNotificationPermissionProvider = FutureProvider.autoDispose<bool?>(
  (ref) => ref.watch(desktopNotifierProvider).permissionGranted(),
);

/// The user closed the "notifications are blocked" bar (until restart).
final chatNotificationWarningDismissedProvider = StateProvider<bool>(
  (ref) => false,
);

final chatControllerProvider = Provider<ChatController>(
  (ref) => ChatController(ref.watch(chatRepositoryProvider)),
);

/// Chat exists per connected ZenTao account.
final chatAccountsProvider = Provider<List<Account>>((ref) {
  final accounts = ref.watch(accountsProvider).asData?.value ?? const [];
  return [
    for (final a in accounts)
      if (a.providerType == ProviderType.zentao) a,
  ];
});

/// The account the user picked in the chat view (null = not picked yet).
final pickedChatAccountProvider = StateProvider<String?>((ref) => null);

/// The account the chat view shows: the picked one while it still exists,
/// else the first ZenTao account.
final selectedChatAccountIdProvider = Provider<String?>((ref) {
  final accounts = ref.watch(chatAccountsProvider);
  final picked = ref.watch(pickedChatAccountProvider);
  if (accounts.any((a) => a.id == picked)) return picked;
  return accounts.isEmpty ? null : accounts.first.id;
});

/// Logs every ZenTao account into chat. Kept alive by `ChatAppBadge`, which
/// wraps the app shell, so unread counts are live before the chat view opens.
final chatAutoConnectProvider = Provider<void>((ref) {
  final controller = ref.watch(chatControllerProvider);
  controller.setReactions(ref.watch(chatReactionsOnProvider));
  // Also applies the attachment cache and video auto-download limits from
  // settings (here because this runs at launch, before the chat view is
  // opened).
  controller.setCacheLimit(
    ref.watch(appSettingsProvider.select((s) => s.chatCacheLimitMb)) *
        1024 *
        1024,
  );
  final (autoVideos, autoVideoMb) = ref.watch(
    appSettingsProvider.select(
      (s) => (s.chatAutoDownloadVideos, s.chatAutoDownloadVideoMb),
    ),
  );
  controller.setVideoAutoDownloadLimit(
    autoVideos ? autoVideoMb * 1024 * 1024 : 0,
  );
  for (final account in ref.watch(chatAccountsProvider)) {
    controller.connect(account.id);
  }
});

final chatStatusProvider = StreamProvider.autoDispose
    .family<ChatConnectionStatus, String>(
      (ref, accountId) =>
          ref.watch(chatRepositoryProvider).watchStatus(accountId),
    );

final chatConversationsProvider = StreamProvider.autoDispose
    .family<List<ChatConversation>, String>(
      (ref, accountId) =>
          ref.watch(chatRepositoryProvider).watchConversations(accountId),
    );

final chatUsersProvider = StreamProvider.autoDispose
    .family<Map<int, ChatUser>, String>(
      (ref, accountId) => ref
          .watch(chatRepositoryProvider)
          .watchUsers(accountId)
          .map((users) => {for (final u in users) u.userId: u}),
    );

/// Unread messages across all ZenTao accounts (sidebar badge).
final chatUnreadTotalProvider = Provider<int>((ref) {
  var total = 0;
  for (final account in ref.watch(chatAccountsProvider)) {
    final chats =
        ref.watch(chatConversationsProvider(account.id)).asData?.value ??
        const [];
    for (final c in chats) {
      if (!c.hidden && !c.archived) total += c.unreadCount;
    }
  }
  return total;
});

/// Unread messages across all ZenTao accounts for the app icon badge: like
/// [chatUnreadTotalProvider], but muted chats stay out of it.
final chatBadgeUnreadProvider = Provider<int>((ref) {
  const count = CountBadgeUnread();
  var total = 0;
  for (final account in ref.watch(chatAccountsProvider)) {
    total += count(
      ref.watch(chatConversationsProvider(account.id)).asData?.value ??
          const [],
    );
  }
  return total;
});

/// The open chat of each account.
final selectedChatGidProvider = StateProvider.family<String?, String>(
  (ref, accountId) => null,
);

/// The tab selected above the chat list.
final chatListTabProvider = StateProvider<ChatListTab>(
  (ref) => ChatListTab.all,
);

/// How many of the listed chats have something unread, for the account the
/// list shows.
final chatUnreadChatsProvider = Provider.autoDispose<int>((ref) {
  final accountId = ref.watch(selectedChatAccountIdProvider);
  if (accountId == null) return 0;
  return const CountUnreadChats()(
    ref.watch(chatConversationsProvider(accountId)).asData?.value ?? const [],
  );
});

/// The chat list filter text.
final chatSearchProvider = StateProvider<String>((ref) => '');

/// The chat picked with ↑ / ↓ in the search box (Enter opens it); cleared
/// whenever the search text changes.
final chatSearchHighlightProvider = StateProvider<String?>((ref) => null);

/// Which messages a thread shows: the newest ones (growing as older pages
/// load), or a window around a message jumped to far back. Dropped when the
/// thread closes, so a chat always reopens on its newest messages.
final chatMessageWindowProvider = StateProvider.autoDispose
    .family<ChatMessageWindow, ChatThreadKey>(
      (ref, key) => const LiveWindow(ChatController.pageSize),
    );

final chatMessagesProvider = StreamProvider.autoDispose
    .family<List<ChatMessage>, ChatThreadKey>((ref, key) {
      final repository = ref.watch(chatRepositoryProvider);
      final reactions = ref.watch(chatReactionsOnProvider);
      return switch (ref.watch(chatMessageWindowProvider(key))) {
        LiveWindow(:final limit) => repository.watchMessages(
          key.accountId,
          key.chatGid,
          limit: limit,
          reactions: reactions,
        ),
        AroundWindow(:final from, :final to) => repository.watchMessagesInRange(
          key.accountId,
          key.chatGid,
          fromIndex: from,
          toIndex: to,
          reactions: reactions,
        ),
      };
    });

/// Attachment bytes (images), kept as a [Result] so a failed download renders
/// as a placeholder instead of an exception.
final chatAttachmentProvider = FutureProvider.autoDispose
    .family<
      Result<Uint8List>,
      ({String accountId, MessageContent content, bool thumbnail})
    >((ref, key) async {
      final result = await ref
          .watch(chatControllerProvider)
          .loadAttachment(key.accountId, key.content, thumbnail: key.thumbnail);
      // Loading an original downloads it: refresh "is it downloaded?" so
      // size badges go away.
      if (!key.thumbnail && result is Ok && ref.mounted) {
        ref.invalidate(
          chatAttachmentCachedProvider((
            accountId: key.accountId,
            content: key.content,
          )),
        );
      }
      return result;
    });

/// Every reply in a chat (threads and "N replies" counts are built from it).
final chatRepliesProvider = StreamProvider.autoDispose
    .family<List<ChatMessage>, ChatThreadKey>(
      (ref, key) => ref
          .watch(chatRepositoryProvider)
          .watchReplies(key.accountId, key.chatGid),
    );

/// Thread summary (count, repliers, last reply) per thread root of a chat.
final chatThreadSummariesProvider = Provider.autoDispose
    .family<Map<int, ThreadSummary>, ChatThreadKey>((ref, key) {
      final replies = ref.watch(chatRepliesProvider(key)).asData?.value;
      if (replies == null) return const {};
      return const BuildReplyThread().summariesByRoot(
        replies,
        reactions: ref.watch(chatReactionsOnProvider),
      );
    });

/// Whether a reply that is just an emoji reads as a reaction (the user's
/// setting, off by default): a chip under the message it answers, a React
/// action, and none of a message's weight (unread, notification, thread).
/// Off, such a reply is a message like any other.
final chatReactionsOnProvider = Provider<bool>(
  (ref) => ref.watch(appSettingsProvider.select((s) => s.chatReactions)),
);

/// The reactions of a chat's messages, by the server id of the message each
/// answers; none while reactions are off.
final chatReactionsProvider = StreamProvider.autoDispose
    .family<Map<int, List<MessageReaction>>, ChatThreadKey>(
      (ref, key) => ref.watch(chatReactionsOnProvider)
          ? ref
                .watch(chatRepositoryProvider)
                .watchReactions(key.accountId, key.chatGid)
          : Stream.value(const {}),
    );

/// Reply count per thread root of a chat.
final chatReplyCountsProvider = Provider.autoDispose
    .family<Map<int, int>, ChatThreadKey>((ref, key) {
      final replies = ref.watch(chatRepliesProvider(key)).asData?.value;
      if (replies == null) return const {};
      return const BuildReplyThread().countsByRoot(
        replies,
        reactions: ref.watch(chatReactionsOnProvider),
      );
    });

/// One message by server id (e.g. the original of a reply).
final chatMessageByIdProvider = StreamProvider.autoDispose
    .family<ChatMessage?, ({ChatThreadKey chat, int serverId})>(
      (ref, key) => ref
          .watch(chatRepositoryProvider)
          .watchMessage(key.chat.accountId, key.chat.chatGid, key.serverId),
    );

/// The reply thread open beside a chat: its root message's server id.
final openReplyThreadProvider = StateProvider.family<int?, ChatThreadKey>(
  (ref, key) => null,
);

/// A message (server id) the chat's list should scroll to — set by tapping a
/// reply's quote.
final chatJumpRequestProvider = StateProvider.family<int?, ChatThreadKey>(
  (ref, key) => null,
);

/// The message (server id) briefly highlighted after a jump to it.
final chatHighlightedMessageProvider =
    StateProvider.family<int?, ChatThreadKey>((ref, key) => null);

/// Panels that can open beside a chat instead of a reply thread. [emoji] is
/// the emoji and sticker picker, expanded out of its popup; [assistant] the
/// AI summary of the chat, [work] its bugs, tasks and merge requests.
enum ChatSidePanel {
  work,
  assistant,
  pinned,
  files,
  info,
  emoji;

  /// Whether it is one of the side panel's own tabs, rather than something
  /// that takes the panel's place.
  bool get isTab => this != emoji;
}

/// A chat's image and file messages stored locally, newest first.
final chatAttachmentsProvider = StreamProvider.autoDispose
    .family<List<ChatMessage>, ChatThreadKey>(
      (ref, key) => ref
          .watch(chatRepositoryProvider)
          .watchAttachments(key.accountId, key.chatGid),
    );

/// The server's role names by code for an account (empty while unknown or
/// offline); used for roles an admin added, which have no name of ours.
final chatRoleNamesProvider = FutureProvider.autoDispose
    .family<Map<String, String>, String>((ref, accountId) async {
      // Asked once online: a failed (offline) ask is not kept, it is asked
      // again when the chat connects. The repository keeps a success.
      final online = ref.watch(
        chatStatusProvider(accountId).select((s) => s.value is ChatOnline),
      );
      if (!online) return const {};
      return switch (await ref
          .watch(chatRepositoryProvider)
          .roleNames(accountId)) {
        Ok(:final value) => value,
        Err() => const {},
      };
    });

/// The side panel's tab last picked in any chat: the one it rests on, Info
/// until one is picked.
final chatPanelTabProvider = StateProvider<ChatSidePanel>(
  (ref) => ChatSidePanel.info,
);

/// The panel the user opened beside a chat; null leaves the resting one. Gone
/// with the chat, so hiding the panel in another chat holds here too.
final chatSidePanelProvider = StateProvider.autoDispose
    .family<ChatSidePanel?, ChatThreadKey>((ref, key) => null);

/// Whether the emoji and sticker picker opens beside the chat (expanded)
/// rather than as a popup over the composer; kept until collapsed.
final chatEmojiDockedProvider = StateProvider<bool>((ref) => false);

/// An emoji picked in the expanded picker of a chat, for its composer to
/// insert at the cursor. Set through null, so the same emoji twice inserts
/// twice.
final chatEmojiInsertProvider = StateProvider.family<String?, ChatThreadKey>(
  (ref, key) => null,
);

/// The signed-in chat user's id per account.
final chatSelfUserIdProvider = StreamProvider.autoDispose.family<int?, String>(
  (ref, accountId) =>
      ref.watch(chatRepositoryProvider).watchSelfUserId(accountId),
);

/// Whether the signed-in user may post in a chat (true until the chat and
/// the user are known, so the composer does not blink away and back).
final chatCanSendProvider = Provider.autoDispose.family<bool, ChatThreadKey>((
  ref,
  key,
) {
  final chat = ref
      .watch(chatConversationsProvider(key.accountId))
      .value
      ?.where((c) => c.gid == key.chatGid)
      .firstOrNull;
  if (chat == null) return true;
  final self = ref.watch(chatSelfUserIdProvider(key.accountId)).value;
  final users = ref.watch(chatUsersProvider(key.accountId)).value;
  return ref
      .watch(chatControllerProvider)
      .canSend(chat, selfUserId: self, selfAccount: users?[self]?.account);
});

/// Whether the signed-in user may pin messages in a chat.
final chatCanPinProvider = Provider.autoDispose.family<bool, ChatThreadKey>((
  ref,
  key,
) {
  final chat = ref
      .watch(chatConversationsProvider(key.accountId))
      .value
      ?.where((c) => c.gid == key.chatGid)
      .firstOrNull;
  if (chat == null) return false;
  final self = ref.watch(chatSelfUserIdProvider(key.accountId)).value;
  final users = ref.watch(chatUsersProvider(key.accountId)).value;
  return ref
      .watch(chatControllerProvider)
      .canPin(chat, selfUserId: self, selfAccount: users?[self]?.account);
});

/// Whether message [serverId] is pinned in its chat.
final chatIsPinnedProvider = Provider.autoDispose
    .family<bool, ({ChatThreadKey chat, int serverId})>(
      (ref, key) =>
          ref
              .watch(chatConversationsProvider(key.chat.accountId))
              .value
              ?.where((c) => c.gid == key.chat.chatGid)
              .firstOrNull
              ?.pinnedMessageIds
              .contains(key.serverId) ??
          false,
    );

/// An attachment of a chat account (the key of the download providers).
typedef ChatAttachmentKey = ({String accountId, MessageContent content});

/// Whether an attachment's original is already downloaded.
final chatAttachmentCachedProvider = FutureProvider.autoDispose
    .family<bool, ChatAttachmentKey>(
      (ref, key) => ref
          .watch(chatRepositoryProvider)
          .isAttachmentCached(key.accountId, key.content),
    );

/// Download progress (0–1) of an attachment's original.
final chatDownloadProgressProvider = StreamProvider.autoDispose
    .family<double, ChatAttachmentKey>(
      (ref, key) => ref
          .watch(chatRepositoryProvider)
          .watchDownloadProgress(key.accountId, key.content),
    );

/// Attachments being downloaded because the user tapped them.
final chatDownloadingProvider = StateProvider<Set<ChatAttachmentKey>>(
  (ref) => const {},
);

/// User ids of a group's members. Kept once known, like their count (see
/// [chatMemberCountProvider]): what shows them has them at once.
final chatMembersProvider = FutureProvider.autoDispose
    .family<Result<List<int>>, ChatThreadKey>((ref, key) async {
      final result = await ref
          .watch(chatRepositoryProvider)
          .members(key.accountId, key.chatGid);
      if (result is Ok && ref.mounted) ref.keepAlive();
      return result;
    });

/// The message a chat's composer is replying to (null = not replying), shown above
/// its input until the reply is sent or cancelled.
final chatReplyDraftProvider =
    StateProvider.family<ChatMessage?, ChatThreadKey>((ref, key) => null);

/// Upload progress (0–1) of a pending file message, by message gid.
final chatUploadProgressProvider = StreamProvider.autoDispose
    .family<double, String>(
      (ref, gid) => ref.watch(chatRepositoryProvider).watchUploadProgress(gid),
    );

/// The picked bytes of an own image still being sent (null once uploaded).
final chatPendingUploadBytesProvider = Provider.autoDispose
    .family<Uint8List?, String>(
      (ref, gid) => ref.watch(chatRepositoryProvider).pendingUploadBytes(gid),
    );

/// Preview frame of an own video still uploading, made from its bytes.
final chatPendingVideoThumbnailProvider = FutureProvider.autoDispose
    .family<Result<Uint8List>, ({String gid, String name})>(
      (ref, key) => ref
          .watch(chatRepositoryProvider)
          .pendingVideoThumbnail(key.gid, key.name),
    );

/// Preview frame of a video message.
final chatVideoThumbnailProvider = FutureProvider.autoDispose
    .family<Result<Uint8List>, ({String accountId, MessageContent video})>((
      ref,
      key,
    ) {
      // Re-made once a video too big to preview is downloaded on request.
      ref.watch(
        chatAttachmentCachedProvider((
          accountId: key.accountId,
          content: key.video,
        )),
      );
      return ref
          .watch(chatControllerProvider)
          .videoThumbnail(key.accountId, key.video);
    });

/// Length of a downloaded video. Waits for the preview frame, whose making
/// downloads small videos, and re-reads once a big one is downloaded on
/// request.
final chatVideoDurationProvider = FutureProvider.autoDispose
    .family<Result<Duration>, ({String accountId, MessageContent video})>((
      ref,
      key,
    ) async {
      await ref.watch(chatVideoThumbnailProvider(key).future);
      return ref
          .watch(chatRepositoryProvider)
          .videoDuration(key.accountId, key.video);
    });

/// Member count of a chat (header subtitle); refetched when the chat opens.
///
/// Kept once known: switching chats otherwise refetched it each time and
/// the header's "N members" blinked out while it loaded. Opening a chat
/// refreshes it in place (the old count shows meanwhile).
final chatMemberCountProvider = FutureProvider.autoDispose
    .family<Result<int>, ChatThreadKey>((ref, key) async {
      final result = await ref
          .watch(chatRepositoryProvider)
          .memberCount(key.accountId, key.chatGid);
      if (result is Ok) ref.keepAlive();
      return result;
    });

/// How many members of a group are online; null until its members are known.
final chatOnlineCountProvider = Provider.autoDispose
    .family<int?, ChatThreadKey>((ref, key) {
      final members = ref.watch(chatMembersProvider(key)).value;
      if (members is! Ok<List<int>>) return null;
      return const CountOnlineMembers()(
        members.value,
        ref.watch(chatUsersProvider(key.accountId)).value ?? const {},
      );
    });

/// Preview card data for a web link in a message (null = nothing to show).
final chatLinkPreviewProvider = FutureProvider.autoDispose
    .family<LinkPreview?, String>((ref, url) async {
      final result = await LoadLinkPreview(getIt<LinkPreviewRepository>())(url);
      // Keep previews while the app runs: the repository caches them anyway,
      // and re-creating the provider on every scroll would flicker.
      ref.keepAlive();
      return result.valueOrNull;
    });
