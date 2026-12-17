import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_state_view.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/entities/chat_message.dart';
import '../../domain/usecases/list_chat_links.dart';
import '../../domain/usecases/seek_older_shared.dart';
import '../../domain/value_objects/message_content.dart';
import '../providers/chat_older_providers.dart';
import '../providers/chat_providers.dart';
import '../providers/chat_shared_attachments_providers.dart';
import '../providers/chat_work_providers.dart';
import 'chat_link_row.dart';
import 'chat_media_stickers_switch.dart';
import 'chat_panels.dart';
import 'chat_period_list.dart';
import 'chat_privacy_mask.dart';
import 'chat_segmented_switch.dart';
import 'chat_shared_files.dart';
import 'chat_side_panel_frame.dart';

enum _Shelf { media, files, links }

/// Everything shared in the chat, one kind at a time: photos and videos (a
/// grid), files, or links (a list each), newest first and by when they were
/// sent, each with a way to the message it came in. From the messages stored
/// on this computer; the end asks the server for older ones.
class ChatFilesPanel extends StatefulWidget {
  const ChatFilesPanel({super.key, required this.thread});

  final ChatThreadKey thread;

  @override
  State<ChatFilesPanel> createState() => _ChatFilesPanelState();
}

class _ChatFilesPanelState extends State<ChatFilesPanel> {
  _Shelf _shelf = _Shelf.media;

  @override
  Widget build(BuildContext context) {
    final l = AppL10n.of(context);
    final side = chatPanelPadding(context);
    final thread = widget.thread;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            side.left,
            0,
            side.right,
            context.spacing.xl,
          ),
          child: ChatSegmentedSwitch(
            labels: [l.chatSharedMedia, l.chatFiles, l.chatSharedLinks],
            selected: _shelf.index,
            onPick: (i) => setState(() => _shelf = _Shelf.values[i]),
          ),
        ),
        Expanded(
          // Each kind starts at its top.
          child: switch (_shelf) {
            _Shelf.media => _Media(thread: thread),
            _Shelf.files => _Files(thread: thread),
            _Shelf.links => _Links(thread: thread),
          },
        ),
      ],
    );
  }
}

/// Goes to [messageId] in the chat; null for a message still being sent.
VoidCallback? _jumpTo(
  BuildContext context,
  WidgetRef ref,
  ChatThreadKey thread,
  int? messageId,
) => messageId == null
    ? null
    : () => jumpFromPanel(context, ref, thread, messageId);

/// What stands in for a list while it is read, or when it could not be.
class _NotRead extends StatelessWidget {
  const _NotRead(this.read, {required this.onRetry});

  final AsyncValue<Object> read;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => read.hasError
      ? AppStateView.error(compact: true, onRetry: onRetry)
      : const AppStateView.loading(compact: true);
}

class _Media extends ConsumerWidget {
  const _Media({required this.thread});

  final ChatThreadKey thread;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppL10n.of(context);
    final read = ref.watch(chatSharedAttachmentsProvider(thread));
    final all = read.value;
    if (all == null) {
      return _NotRead(
        read,
        onRetry: () => ref.invalidate(chatAttachmentsProvider(thread)),
      );
    }
    final media = splitChatAttachments(all).media;
    final images = [
      for (final m in media)
        if (m.content case final ImageContent image) image,
    ];
    return ChatPeriodList<ChatMessage>(
      thread: thread,
      wanted: const SharedMedia(),
      items: media,
      at: (m) => m.sentAt,
      none: ref.watch(chatHasOlderProvider(thread))
          ? l.chatNoMediaLoaded
          : l.chatNoMedia,
      leading: const ChatMediaStickersSwitch(),
      rows: (items) => [
        for (final line in items.slices(ChatMediaLine.columns))
          (context) => Padding(
            padding: EdgeInsets.only(bottom: context.spacing.xs),
            child: ChatPrivacyCover(
              child: ChatMediaLine(
                accountId: thread.accountId,
                media: line,
                images: images,
                onView: (m) => _jumpTo(context, ref, thread, m.serverId),
              ),
            ),
          ),
      ],
    );
  }
}

class _Files extends ConsumerWidget {
  const _Files({required this.thread});

  final ChatThreadKey thread;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppL10n.of(context);
    final read = ref.watch(chatSharedAttachmentsProvider(thread));
    final all = read.value;
    if (all == null) {
      return _NotRead(
        read,
        onRetry: () => ref.invalidate(chatAttachmentsProvider(thread)),
      );
    }
    final users =
        ref.watch(chatUsersProvider(thread.accountId)).value ?? const {};
    return ChatPeriodList<ChatMessage>(
      thread: thread,
      wanted: const SharedFiles(),
      items: splitChatAttachments(all).files,
      at: (m) => m.sentAt,
      none: ref.watch(chatHasOlderProvider(thread))
          ? l.chatNoFilesLoaded
          : l.chatNoFiles,
      rows: (items) => [
        for (final m in items)
          (context) => ChatPrivacyFade(
            key: ValueKey(m.gid),
            child: ChatFileRow(
              message: m,
              file: m.content as FileContent,
              users: users,
              onView: _jumpTo(context, ref, thread, m.serverId),
            ),
          ),
      ],
    );
  }
}

class _Links extends ConsumerWidget {
  const _Links({required this.thread});

  final ChatThreadKey thread;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppL10n.of(context);
    final read = ref.watch(chatSharedLinksProvider(thread));
    final links = read.value;
    if (links == null) {
      return _NotRead(
        read,
        onRetry: () => ref.invalidate(chatLinkMessagesProvider(thread)),
      );
    }
    final users =
        ref.watch(chatUsersProvider(thread.accountId)).value ?? const {};
    return ChatPeriodList<ChatSharedLink>(
      thread: thread,
      wanted: const SharedLinks(),
      items: links,
      at: (link) => link.at,
      none: ref.watch(chatHasOlderProvider(thread))
          ? l.chatNoLinksLoaded
          : l.chatNoLinks,
      rows: (items) => [
        for (final link in items)
          (context) => ChatPrivacyFade(
            key: ValueKey(link.url),
            child: ChatLinkRow(
              link: link,
              users: users,
              onView: _jumpTo(context, ref, thread, link.messageId),
            ),
          ),
      ],
    );
  }
}
