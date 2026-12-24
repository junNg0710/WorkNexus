import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/app_localizations.dart';
import '../../domain/entities/chat_message.dart';
import '../../domain/value_objects/chat_media_kind.dart';
import '../../domain/value_objects/message_content.dart';
import '../providers/chat_providers.dart';
import 'attachment_download.dart';
import 'chat_file_tile.dart';
import 'chat_upload_overlay.dart';
import 'chat_video_tile.dart';

/// A file message. A sent video is a preview frame with a play button that
/// plays in-app; any other file is a tile that downloads and opens with the
/// system's default app. While an own file uploads, the tile shows progress.
class FileBody extends ConsumerStatefulWidget {
  const FileBody({
    super.key,
    required this.accountId,
    required this.message,
    required this.file,
    this.card = false,
  });

  final String accountId;
  final ChatMessage message;
  final FileContent file;

  /// Draws the tile as a card of its own rather than as part of a bubble.
  final bool card;

  @override
  ConsumerState<FileBody> createState() => _FileBodyState();
}

class _FileBodyState extends ConsumerState<FileBody> {
  bool get _sent => widget.file.fileId > 0 && !widget.message.deleted;

  ChatAttachmentKey get _key =>
      (accountId: widget.accountId, content: widget.file);

  Future<void> _open() => openChatFile(
    context,
    ref,
    accountId: widget.accountId,
    file: widget.file,
    chatGid: widget.message.chatGid,
  );

  @override
  Widget build(BuildContext context) {
    if (_sent && isVideoFile(widget.file)) {
      return ChatVideoTile(
        accountId: widget.accountId,
        file: widget.file,
        chatGid: widget.message.chatGid,
        messageGid: widget.message.gid,
        onFullScreen: _open,
      );
    }
    final uploading =
        widget.message.sendState == SendState.pending &&
        widget.file.fileId == 0;
    // An own video not uploaded yet is still drawn as a video (from the
    // picked bytes) rather than as a file tile.
    if (!_sent &&
        widget.file.fileId == 0 &&
        widget.message.sendState != SendState.sent &&
        isVideoFile(widget.file)) {
      return ChatVideoTile(
        accountId: widget.accountId,
        file: widget.file,
        uploadGid: widget.message.gid,
        uploading: uploading,
      );
    }
    final downloading = ref.watch(
      chatDownloadingProvider.select((d) => d.contains(_key)),
    );
    final cached = _sent
        ? ref.watch(chatAttachmentCachedProvider(_key)).value
        : null;
    return ChatFileTile(
      file: widget.file,
      card: widget.card,
      opening: downloading,
      onDevice: downloading ? null : cached,
      onReveal: _sent && !downloading && cached == true
          ? () => revealAttachment(
              context,
              ref,
              accountId: widget.accountId,
              content: widget.file,
            )
          : null,
      onSave: _sent && !downloading
          ? () => saveAttachment(
              context,
              ref,
              accountId: widget.accountId,
              content: widget.file,
              name: widget.file.name,
            )
          : null,
      onTap: _sent && !downloading ? _open : null,
      cancelTooltip: uploading ? AppL10n.of(context).chatCancelUpload : null,
      onCancel: uploading
          ? () => cancelChatUpload(
              context,
              ref,
              accountId: widget.accountId,
              messageGid: widget.message.gid,
            )
          : downloading
          ? () => cancelAttachmentDownload(
              ref,
              accountId: widget.accountId,
              content: widget.file,
            )
          : null,
      progress: uploading
          ? ref.watch(chatUploadProgressProvider(widget.message.gid)).value ?? 0
          : downloading
          ? ref.watch(chatDownloadProgressProvider(_key)).value
          : null,
    );
  }
}
