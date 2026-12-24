import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/chat_colors.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/value_objects/message_content.dart';
import 'chat_bubble_theme.dart';
import 'chat_file_action_button.dart';
import 'chat_file_badge.dart';
import 'chat_labels.dart';

/// Extension badge, name, size and where the file is (this device or only
/// the server); while it uploads or downloads the badge turns into a ring
/// filling with [progress] (0–1). A sent file has "save as" on the right,
/// and "show in folder" once it is on this device.
class ChatFileTile extends StatelessWidget {
  const ChatFileTile({
    super.key,
    required this.file,
    required this.opening,
    required this.onTap,
    this.onDevice,
    this.progress,
    this.onCancel,
    this.cancelTooltip,
    this.onReveal,
    this.onSave,
    this.card = false,
  });

  final FileContent file;
  final bool opening;
  final VoidCallback? onTap;

  /// Whether the file is downloaded; null while unknown or moving.
  final bool? onDevice;
  final double? progress;

  /// Set while it downloads or uploads: hovering the badge shows a ✕ that
  /// stops it.
  final VoidCallback? onCancel;

  /// The stop button's tooltip; defaults to "Cancel download".
  final String? cancelTooltip;

  /// Shows the file in the system file manager; set once it is on this
  /// device.
  final VoidCallback? onReveal;

  /// Saves a copy where the user picks (downloading it first).
  final VoidCallback? onSave;

  /// A card on the canvas: its own fill and hairline, as wide as other files.
  final bool card;

  @override
  Widget build(BuildContext context) {
    final s = context.spacing;
    final l = AppL10n.of(context);
    final meta = ChatBubbleTheme.of(context).meta;
    final metaStyle = context.typography.caption.copyWith(color: meta);
    final radius = BorderRadius.circular(
      card ? context.radii.lg : context.radii.md,
    );
    final tile = InkWell(
      mouseCursor: WidgetStateMouseCursor.clickable,
      onTap: onTap,
      borderRadius: radius,
      child: Container(
        constraints: card
            ? BoxConstraints.tightFor(width: context.sizes.fileCard)
            : BoxConstraints(minWidth: context.sizes.fileTileMin),
        padding: card ? EdgeInsets.all(s.lg) : null,
        child: Row(
          mainAxisSize: card ? MainAxisSize.max : MainAxisSize.min,
          children: [
            ChatFileBadge(
              fileName: file.name,
              busy: opening || progress != null,
              progress: progress,
              onCancel: onCancel,
              cancelTooltip: cancelTooltip,
            ),
            SizedBox(width: s.lg),
            Flexible(
              fit: card ? FlexFit.tight : FlexFit.loose,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    file.name,
                    maxLines: card ? 1 : 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.typography.bodyStrong.copyWith(
                      color: ChatBubbleTheme.of(context).text,
                    ),
                  ),
                  SizedBox(height: s.xxs),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        formatTransfer(file.size, progress),
                        style: metaStyle,
                      ),
                      if (onDevice case final here?) ...[
                        SizedBox(width: s.md),
                        Icon(
                          here
                              ? LucideIcons.circleCheck300
                              : LucideIcons.cloudCheck300,
                          size: s.xl2,
                          color: meta,
                        ),
                        SizedBox(width: s.xs),
                        Flexible(
                          child: Text(
                            here ? l.chatFileOnDevice : l.chatFileOnCloud,
                            overflow: TextOverflow.ellipsis,
                            style: metaStyle,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            if (onReveal case final reveal?) ...[
              SizedBox(width: s.lg),
              ChatFileActionButton(
                icon: LucideIcons.folder300,
                tooltip: l.chatShowInFolder,
                onPressed: reveal,
              ),
            ],
            if (onSave case final save?) ...[
              SizedBox(width: s.md),
              ChatFileActionButton(
                icon: LucideIcons.download300,
                tooltip: l.chatSaveAs,
                onPressed: save,
              ),
            ],
          ],
        ),
      ),
    );
    if (!card) return tile;
    return Material(
      color: context.chatColors.tile,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: context.colors.border),
      ),
      child: tile,
    );
  }
}
