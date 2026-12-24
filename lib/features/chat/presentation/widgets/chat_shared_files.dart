import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/chat_colors.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/entities/chat_message.dart';
import '../../domain/entities/chat_user.dart';
import '../../domain/value_objects/message_content.dart';
import '../providers/chat_providers.dart';
import 'attachment_download.dart';
import 'cancel_download_button.dart';
import 'chat_labels.dart';
import 'chat_media_grid_thumb.dart';
import 'chat_sent_line.dart';
import 'chat_view_in_chat_button.dart';
import 'message_context_menu.dart';

/// One line of the grid of a chat's images and videos, as square thumbnails;
/// a tap opens the image viewer (browsing the chat's images) or plays the
/// video, and pointing at one offers the way to its message ([onView]). A
/// line and not the whole grid: a thumbnail may load its picture in full, so
/// only those scrolled to are built.
class ChatMediaLine extends StatelessWidget {
  const ChatMediaLine({
    super.key,
    required this.accountId,
    required this.media,
    required this.images,
    required this.onView,
  });

  /// How many stand in a line.
  static const columns = 3;

  final String accountId;

  /// Image messages and video file messages, at most [columns] of them.
  final List<ChatMessage> media;

  /// Every image of the chat, which the viewer browses.
  final List<ImageContent> images;

  /// Goes to the message a picture came in; null when there is none to go to.
  final VoidCallback? Function(ChatMessage message) onView;

  @override
  Widget build(BuildContext context) => Row(
    spacing: context.spacing.xs,
    children: [
      for (final m in media)
        Expanded(
          child: AspectRatio(
            aspectRatio: 1,
            child: ChatMediaGridThumb(
              accountId: accountId,
              chatGid: m.chatGid,
              content: m.content,
              images: images,
              onView: onView(m),
            ),
          ),
        ),
      for (var i = media.length; i < columns; i++) const Spacer(),
    ],
  );
}

/// One shared file: extension badge, name, who sent it, when and its size; a
/// tap downloads (when needed) and opens it, a right-click saves it or shows
/// where it is.
class ChatFileRow extends ConsumerWidget {
  const ChatFileRow({
    super.key,
    required this.message,
    required this.file,
    required this.users,
    required this.onView,
  });

  final ChatMessage message;
  final FileContent file;
  final Map<int, ChatUser> users;

  /// Goes to the message it came in; null when there is none to go to.
  final VoidCallback? onView;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final s = context.spacing;
    final key = (accountId: message.accountId, content: file);
    final downloading = ref.watch(
      chatDownloadingProvider.select((d) => d.contains(key)),
    );
    final progress = downloading
        ? ref.watch(chatDownloadProgressProvider(key)).value ?? 0
        : null;
    final cached = ref.watch(chatAttachmentCachedProvider(key)).value ?? false;
    final l = AppL10n.of(context);
    return InkWell(
      mouseCursor: WidgetStateMouseCursor.clickable,
      borderRadius: BorderRadius.circular(context.radii.md),
      onTap: downloading
          ? null
          : () => openChatFile(
              context,
              ref,
              accountId: message.accountId,
              file: file,
              chatGid: message.chatGid,
            ),
      onSecondaryTapUp: downloading
          ? null
          : (tap) => showMessageContextMenu(
              context,
              at: tap.globalPosition,
              // The same as the file's message offers.
              actions: [
                (
                  icon: LucideIcons.download300,
                  tooltip: l.chatSaveAs,
                  destructive: false,
                  onTap: () => saveAttachment(
                    context,
                    ref,
                    accountId: message.accountId,
                    content: file,
                    name: file.name,
                  ),
                ),
                if (cached)
                  (
                    icon: LucideIcons.folder300,
                    tooltip: l.chatShowInFolder,
                    destructive: false,
                    onTap: () => revealAttachment(
                      context,
                      ref,
                      accountId: message.accountId,
                      content: file,
                    ),
                  ),
              ],
            ),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: s.md),
        child: Row(
          children: [
            Container(
              width: context.sizes.controlLg,
              height: context.sizes.controlLg,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: context.chatColors.inset,
                borderRadius: BorderRadius.circular(context.radii.md),
              ),
              child: downloading
                  ? SizedBox.square(
                      dimension: s.xl3,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: c.textSecondary,
                      ),
                    )
                  : Text(
                      chatFileBadge(file.name),
                      style: context.typography.captionStrong.copyWith(
                        color: c.textSecondary,
                      ),
                    ),
            ),
            SizedBox(width: s.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    file.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.typography.bodyStrong.copyWith(
                      color: c.textPrimary,
                    ),
                  ),
                  if (progress == null)
                    ChatSentLine(
                      users: users,
                      senderId: message.senderId,
                      at: message.sentAt,
                      more: formatFileSize(file.size),
                    )
                  else ...[
                    Text(
                      formatTransfer(file.size, progress),
                      style: context.typography.bodySm.copyWith(
                        color: c.textSecondary,
                      ),
                    ),
                    SizedBox(height: s.xs),
                    LinearProgressIndicator(
                      value: progress,
                      minHeight: s.xxs,
                      borderRadius: BorderRadius.circular(context.radii.pill),
                    ),
                  ],
                ],
              ),
            ),
            if (downloading)
              CancelDownloadButton(
                onPressed: () => cancelAttachmentDownload(
                  ref,
                  accountId: message.accountId,
                  content: file,
                ),
              )
            else if (onView case final view?)
              ChatViewInChatButton(onTap: view),
          ],
        ),
      ),
    );
  }
}

/// Splits a chat's attachment messages into media (images, videos) and
/// other files.
({List<ChatMessage> media, List<ChatMessage> files}) splitChatAttachments(
  List<ChatMessage> messages,
) {
  final media = <ChatMessage>[];
  final files = <ChatMessage>[];
  for (final m in messages) {
    switch (m.content) {
      case ImageContent():
        media.add(m);
      case final FileContent f when f.fileId > 0:
        (isVideoFile(f) ? media : files).add(m);
      default:
        break;
    }
  }
  return (media: media, files: files);
}
