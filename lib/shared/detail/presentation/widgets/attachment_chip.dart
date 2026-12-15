import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/hover_surface.dart';
import 'attachment_kinds.dart';

/// A chip naming a file attached to a timeline entry (e.g. a reopen with an
/// added screen recording). Opens the file when [onTap] is set.
class AttachmentChip extends StatelessWidget {
  const AttachmentChip(this.name, {super.key, this.onTap});
  final String name;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tappable = onTap != null;
    // A file that opens reads as a link (accent, with its kind's icon) so it
    // doesn't look like the static label of a file that's gone.
    final ink = tappable ? c.accent : c.textSecondary;
    return HoverSurface(
      onTap: onTap,
      padding: EdgeInsets.symmetric(
        horizontal: context.spacing.sm,
        vertical: context.spacing.xxs,
      ),
      color: tappable ? c.selectionFill : c.surfaceSubtle,
      borderRadius: BorderRadius.circular(context.radii.sm),
      border: Border.all(color: tappable ? c.selectionBorder : c.border),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            tappable ? _iconFor(name) : LucideIcons.paperclip300,
            size: context.sizes.iconXs,
            color: tappable ? ink : c.textTertiary,
          ),
          SizedBox(width: context.spacing.xs),
          Flexible(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.typography.caption.copyWith(color: ink),
            ),
          ),
        ],
      ),
    );
  }

  static IconData _iconFor(String name) {
    final dot = name.lastIndexOf('.');
    final ext = dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
    if (kVideoExts.contains(ext)) return LucideIcons.circlePlay300;
    if (kImageExts.contains(ext)) return LucideIcons.image300;
    return LucideIcons.eye300;
  }
}
