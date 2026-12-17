import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:video_player/video_player.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/value_objects/message_content.dart';
import '../providers/chat_providers.dart';
import 'attachment_download.dart';
import 'attachment_download_badge.dart';
import 'chat_play_disc.dart';
import 'chat_upload_overlay.dart';
import 'chat_video_controls.dart' show formatVideoTime;
import 'chat_video_tile_parts.dart';

/// The middle of the frame: the upload's or download's progress (hover for a
/// ✕ that stops it), a spinner while the player starts, else play — hidden
/// while it plays. Only the progress takes the pointer; the rest lets taps
/// through to the frame.
class ChatVideoCentreControl extends ConsumerWidget {
  const ChatVideoCentreControl({
    super.key,
    required this.accountId,
    required this.file,
    required this.uploadGid,
    required this.uploading,
    required this.starting,
    required this.player,
  });

  final String accountId;
  final FileContent file;
  final String? uploadGid;
  final bool uploading;
  final bool starting;
  final VideoPlayerController? player;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppL10n.of(context);
    if (uploadGid case final gid?) {
      return uploading
          ? ChatVideoCancelDisc(
              tooltip: l.chatCancelUpload,
              onCancel: () => cancelChatUpload(
                context,
                ref,
                accountId: accountId,
                messageGid: gid,
              ),
              child: ChatVideoUploadRing(messageGid: gid),
            )
          : const SizedBox.shrink();
    }
    final key = (accountId: accountId, content: file);
    if (ref.watch(chatDownloadingProvider.select((d) => d.contains(key)))) {
      return ChatVideoCancelDisc(
        tooltip: l.chatCancelDownload,
        onCancel: () =>
            cancelAttachmentDownload(ref, accountId: accountId, content: file),
        child: ChatVideoProgressRing(
          value: ref.watch(chatDownloadProgressProvider(key)).value,
        ),
      );
    }
    if (starting) {
      return const IgnorePointer(
        child: ChatVideoDisc(child: ChatVideoProgressRing(value: null)),
      );
    }
    final p = player;
    if (p == null) return const IgnorePointer(child: ChatPlayDisc());
    return IgnorePointer(
      child: ValueListenableBuilder(
        valueListenable: p,
        builder: (context, v, _) =>
            v.isPlaying ? const SizedBox.shrink() : const ChatPlayDisc(),
      ),
    );
  }
}

/// The length — position / length while it plays — with the download arrow
/// beside it while the video is not on this device yet.
class ChatVideoTimeCorner extends StatelessWidget {
  const ChatVideoTimeCorner({
    super.key,
    required this.accountId,
    required this.file,
    required this.player,
    required this.duration,
    required this.showDownload,
  });

  final String accountId;
  final FileContent file;
  final VideoPlayerController? player;
  final Duration? duration;
  final bool showDownload;

  @override
  Widget build(BuildContext context) {
    final p = player;
    final known = duration;
    final Widget time = p != null
        ? ValueListenableBuilder(
            valueListenable: p,
            builder: (context, v, _) => ChatVideoPill(
              text:
                  '${formatVideoTime(v.position)} / '
                  '${formatVideoTime(v.duration)}',
            ),
          )
        : known != null
        ? ChatVideoPill(text: formatVideoTime(known))
        : const SizedBox.shrink();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        time,
        if (showDownload && p == null) ...[
          SizedBox(width: context.spacing.xs),
          // The size already shows at the top: just the arrow.
          AttachmentDownloadBadge(accountId: accountId, content: file, size: 0),
        ],
      ],
    );
  }
}

/// The player's failed state on the dark backdrop: a plain "couldn't play"
/// with the cause as [detail] under it.
class ChatVideoFailure extends StatelessWidget {
  const ChatVideoFailure({super.key, required this.detail});

  final String detail;

  @override
  Widget build(BuildContext context) {
    final ink = context.colors.onScrim;
    final s = context.spacing;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(LucideIcons.videoOff300, size: context.sizes.iconXl, color: ink),
        SizedBox(height: s.md),
        Text(
          AppL10n.of(context).chatVideoFailed,
          style: context.typography.titleSm.copyWith(color: ink),
        ),
        SizedBox(height: s.xs),
        Text(
          detail,
          textAlign: TextAlign.center,
          style: context.typography.bodySm.copyWith(
            color: ink.withValues(alpha: 0.75),
          ),
        ),
      ],
    );
  }
}
