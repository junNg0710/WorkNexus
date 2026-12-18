import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/value_objects/message_content.dart';
import '../../domain/value_objects/sticker_file_name.dart';
import 'chat_labels.dart';
import 'chat_media_source.dart';
import 'chat_media_viewer_bar.dart';
import 'chat_viewer_stickers_button.dart';

/// The image viewer's top bar: who sent it and when, its name, size and
/// position, then one-click groups — zoom, fit and rotate; copy, save, save as sticker and
/// open-with — and close.
class ChatImageViewerBar extends StatelessWidget {
  const ChatImageViewerBar({
    super.key,
    required this.image,
    required this.position,
    required this.transform,
    required this.onZoomIn,
    required this.onZoomOut,
    required this.onFit,
    required this.onRotate,
    required this.onCopy,
    required this.onSave,
    required this.onSaveSticker,
    required this.onOpenExternally,
    required this.onClose,
    this.source,
    this.fullWindow = true,
    this.onToggleFullWindow,
  });

  final ImageContent image;

  /// Who sent it and when; its name is the title while that is not known.
  final ChatMediaSource? source;

  /// "3 of 12" within the chat's images; null when it is the only one.
  final String? position;
  final TransformationController transform;
  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;
  final VoidCallback onFit;
  final VoidCallback onRotate;

  /// Null until the original has loaded.
  final VoidCallback? onCopy;
  final VoidCallback onSave;

  /// Keeps the image as a sticker; null once it was saved.
  final VoidCallback? onSaveSticker;
  final VoidCallback onOpenExternally;
  final VoidCallback onClose;

  /// Whether the viewer fills the window, rather than a smaller window.
  final bool fullWindow;

  /// Expand / Restore, beside Close; null leaves it out.
  final VoidCallback? onToggleFullWindow;

  @override
  Widget build(BuildContext context) {
    final s = context.spacing;
    final l = AppL10n.of(context);
    final w = image.width;
    final h = image.height;
    final name = StickerFileName.shown(image.name);
    final source = this.source;
    return ChatMediaViewerBar(
      title: source?.title ?? name,
      details: [
        if (source != null) name,
        if (image.size > 0) formatFileSize(image.size),
        if (w != null && h != null) '$w×$h',
        ?position,
      ],
      onViewInChat: source?.viewInChat,
      onClose: onClose,
      atWindowCorner: fullWindow,
      actions: [
        ChatViewerButton(
          icon: LucideIcons.zoomOut300,
          tooltip: l.chatZoomOut,
          onPressed: onZoomOut,
        ),
        ValueListenableBuilder(
          valueListenable: transform,
          builder: (context, matrix, _) => SizedBox(
            width: s.xl6 * 1.4,
            child: Text(
              '${(matrix.getMaxScaleOnAxis() * 100).round()}%',
              textAlign: TextAlign.center,
              style: context.typography.captionStrong.copyWith(
                color: context.colors.onScrim,
              ),
            ),
          ),
        ),
        ChatViewerButton(
          icon: LucideIcons.zoomIn300,
          tooltip: l.chatZoomIn,
          onPressed: onZoomIn,
        ),
        ChatViewerButton(
          icon: LucideIcons.minimize2300,
          tooltip: l.chatZoomFit,
          onPressed: onFit,
        ),
        ChatViewerButton(
          icon: LucideIcons.rotateCw300,
          tooltip: l.chatRotate,
          onPressed: onRotate,
        ),
        const ChatViewerStickersButton(),
        const ChatViewerDivider(),
        ChatViewerButton(
          icon: LucideIcons.copy300,
          tooltip: l.chatCopyImage,
          onPressed: onCopy,
        ),
        ChatViewerButton(
          icon: LucideIcons.download300,
          tooltip: l.chatSaveAs,
          onPressed: onSave,
        ),
        ChatViewerButton(
          icon: onSaveSticker == null
              ? LucideIcons.check300
              : LucideIcons.sticker300,
          tooltip: onSaveSticker == null
              ? l.chatStickerSaved
              : l.chatSaveSticker,
          onPressed: onSaveSticker,
        ),
        ChatViewerButton(
          icon: LucideIcons.squareArrowOutUpRight300,
          tooltip: l.chatOpenWith,
          onPressed: onOpenExternally,
        ),
        if (onToggleFullWindow case final toggle?) ...[
          const ChatViewerDivider(),
          ChatViewerButton(
            icon: fullWindow
                ? LucideIcons.minimize300
                : LucideIcons.maximize300,
            tooltip: fullWindow ? l.chatViewerRestore : l.chatViewerExpand,
            onPressed: toggle,
          ),
        ],
      ],
    );
  }
}
