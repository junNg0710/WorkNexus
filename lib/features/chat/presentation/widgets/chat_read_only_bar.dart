import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_borders.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/chat_colors.dart';
import '../../../../l10n/app_localizations.dart';
import 'chat_column.dart';

/// Takes the composer's place in a chat the user may not post in.
class ChatReadOnlyBar extends StatelessWidget {
  const ChatReadOnlyBar({super.key, required this.adminsOnly});

  /// The chat lets only its admins post (else a list of people does).
  final bool adminsOnly;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = context.spacing;
    final l = AppL10n.of(context);
    return ChatColumn(
      child: Container(
        margin: EdgeInsets.only(top: s.sm, bottom: s.xl3),
        padding: EdgeInsets.all(s.xl),
        decoration: BoxDecoration(
          color: context.chatColors.tile,
          borderRadius: BorderRadius.circular(context.radii.bubble),
          border: Border.fromBorderSide(context.hairlineSide),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(LucideIcons.lock300, size: s.xl3, color: c.textTertiary),
            SizedBox(width: s.md),
            Flexible(
              child: Text(
                adminsOnly ? l.chatReadOnlyAdmins : l.chatReadOnly,
                textAlign: TextAlign.center,
                style: context.typography.secondary.copyWith(
                  color: c.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
