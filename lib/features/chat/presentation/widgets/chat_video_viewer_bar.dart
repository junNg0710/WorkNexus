import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:video_player/video_player.dart';

import '../../../../core/platform/open_external.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/value_objects/message_content.dart';
import 'chat_labels.dart';
import 'chat_media_source.dart';
import 'chat_media_viewer_bar.dart';
import 'chat_video_controls.dart';

/// The video viewer's top bar: what is playing, then save, open with,
/// Expand / Restore and close.
class ChatVideoViewerBar extends StatelessWidget {
  const ChatVideoViewerBar({
    super.key,
    required this.video,
    required this.player,
    required this.source,
    required this.path,
    required this.onSave,
    required this.onClose,
    required this.fullWindow,
    this.onToggleFullWindow,
  });

  final FileContent video;

  /// Null until the video can play.
  final VideoPlayerController? player;

  /// The chat message it was sent in, when known.
  final ChatMediaSource? source;

  /// The file on disk, for "Open with"; null while it streams.
  final String? path;
  final VoidCallback onSave;
  final VoidCallback onClose;

  /// Whether the viewer fills the window, rather than a smaller window.
  final bool fullWindow;

  /// Expand / Restore; null leaves it out (the window is full screen).
  final VoidCallback? onToggleFullWindow;

  @override
  Widget build(BuildContext context) {
    final l = AppL10n.of(context);
    final player = this.player;
    final path = this.path;
    final size = player?.value.size;
    return ChatMediaViewerBar(
      title: source?.title ?? video.name,
      details: [
        if (source != null) video.name,
        if (video.size > 0) formatFileSize(video.size),
        if (size != null && size.width > 0)
          '${size.width.round()}×${size.height.round()}',
        if (player != null) formatVideoTime(player.value.duration),
      ],
      onViewInChat: source?.viewInChat,
      onClose: onClose,
      atWindowCorner: fullWindow,
      actions: [
        ChatViewerButton(
          icon: LucideIcons.download300,
          tooltip: l.chatSaveAs,
          onPressed: player == null ? null : onSave,
        ),
        ChatViewerButton(
          icon: LucideIcons.squareArrowOutUpRight300,
          tooltip: l.chatOpenWith,
          onPressed: path == null ? null : () => openExternally(path),
        ),
        if (onToggleFullWindow case final toggle?)
          ChatViewerWindowButton(fullWindow: fullWindow, onPressed: toggle),
      ],
    );
  }
}
