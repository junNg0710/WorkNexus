import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../l10n/app_localizations.dart';
import '../theme/app_colors.dart';
import '../theme/app_radii.dart';
import '../theme/app_sizes.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import 'app_icon_button.dart';

/// A small removable chip — an attached file, a picked build or user — in
/// the app's quiet chip style instead of Material's outlined one.
class EditorChip extends StatelessWidget {
  const EditorChip({
    super.key,
    required this.label,
    required this.onRemove,
    this.icon,
    this.maxWidth,
  });

  final String label;
  final VoidCallback onRemove;
  final IconData? icon;

  /// Caps long file names.
  final double? maxWidth;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = context.spacing;
    final text = Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: context.typography.bodySm.copyWith(color: c.textPrimary),
    );
    return Container(
      padding: EdgeInsets.fromLTRB(s.md, 0, s.xxs, 0),
      decoration: BoxDecoration(
        color: c.mixT(c.accent, 0.08),
        borderRadius: BorderRadius.circular(context.radii.md),
        border: Border.all(color: c.mixT(c.accent, 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon case final icon?) ...[
            Icon(icon, size: context.sizes.iconSm, color: c.accent),
            SizedBox(width: s.xs),
          ],
          Flexible(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: maxWidth ?? double.infinity,
              ),
              child: text,
            ),
          ),
          SizedBox(width: s.xxs),
          AppIconButton(
            icon: LucideIcons.x300,
            tooltip: AppL10n.of(context).ticketEditorRemoveItem,
            size: AppIconButtonSize.small,
            color: c.textTertiary,
            onPressed: onRemove,
          ),
        ],
      ),
    );
  }
}
