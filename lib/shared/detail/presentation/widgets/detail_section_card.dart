import 'package:flutter/material.dart';

import '../../../../core/theme/app_borders.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';

/// One section of a ticket's page as a card of its own: a header with the
/// [title], a quiet [note] beside it and [trailing] controls, then each of
/// [blocks] under a hairline. A block sets its own inset
/// ([DetailSectionCard.inset] for text, none for a list of rows).
class DetailSectionCard extends StatelessWidget {
  const DetailSectionCard({
    super.key,
    required this.title,
    this.note,
    this.trailing = const [],
    this.blocks = const [],
  });

  final String title;
  final String? note;
  final List<Widget> trailing;
  final List<Widget> blocks;

  /// The inset of a block of text or of fields.
  static EdgeInsets inset(BuildContext context) => EdgeInsets.fromLTRB(
    context.spacing.xl3,
    context.spacing.xl,
    context.spacing.xl3,
    context.spacing.xl2,
  );

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = context.spacing;
    final t = context.typography;
    final radius = BorderRadius.circular(context.radii.lg);
    // A Material, so the hover of a row in the card shows on its ground.
    return Material(
      color: c.card,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: c.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(minHeight: s.xl6 + s.xs),
            child: Padding(
              padding: EdgeInsets.fromLTRB(s.xl3, s.xs, s.md, s.xs),
              child: Row(
                spacing: s.md,
                children: [
                  Text(
                    title,
                    style: t.subtitle.copyWith(
                      fontWeight: FontWeight.w600,
                      color: c.textPrimary,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      note ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.body.copyWith(color: c.textSecondary),
                    ),
                  ),
                  ...trailing,
                ],
              ),
            ),
          ),
          for (final block in blocks)
            DecoratedBox(
              decoration: BoxDecoration(
                border: Border(top: context.hairlineSide),
              ),
              child: block,
            ),
        ],
      ),
    );
  }
}
