import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_borders.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_icon_button.dart';
import '../../../../l10n/app_localizations.dart';
import 'board_column_empty_slot.dart';

/// One kanban column's chrome, shared by every board: a structured header
/// (status [dot], [label], count [badge], hairline divider) over the scrolling
/// cards. A column with no items renders an intentional [BoardColumnEmptySlot].
/// [highlighted] tints the frame while a dragged card hovers over it.
class BoardColumnFrame extends StatelessWidget {
  const BoardColumnFrame({
    super.key,
    required this.dot,
    required this.label,
    required this.badge,
    required this.itemCount,
    required this.itemBuilder,
    this.highlighted = false,
    this.onFold,
    this.width,
    this.side,
    this.flat = false,
  });

  final Widget dot;
  final String label;
  final Widget badge;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final bool highlighted;

  /// Folds the column to a strip (see `BoardFoldedColumn`); no fold button
  /// without it.
  final VoidCallback? onFold;

  /// The column's width; the board's standard one when null.
  final double? width;

  /// A few quiet words at the header's end, like what the column waits on;
  /// given (even empty), the count follows the name instead of ending the
  /// header.
  final String? side;

  /// The 2.0 column: a filled inset with no outline or divider, a slimmer
  /// header and the cards close to its edges. Off for the boards that keep
  /// the older look.
  final bool flat;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = context.spacing;
    final border = flat
        ? Border.all(
            color: highlighted ? c.accent : Colors.transparent,
            width: context.borders.thick,
          )
        : highlighted
        ? Border.all(color: c.accent, width: context.borders.hairline)
        : context.cardBorder;
    final header = flat
        ? SizedBox(
            height: context.sizes.boardColumnHeader,
            child: Padding(
              padding: EdgeInsets.fromLTRB(s.xl, 0, s.sm, 0),
              child: _HeaderRow(
                dot: dot,
                label: label,
                badge: badge,
                side: side,
                onFold: onFold,
                flat: true,
              ),
            ),
          )
        : Container(
            padding: EdgeInsets.fromLTRB(s.xl, s.lg, s.xl, s.md),
            decoration: BoxDecoration(
              border: Border(bottom: context.hairlineSide),
            ),
            child: _HeaderRow(
              dot: dot,
              label: label,
              badge: badge,
              side: side,
              onFold: onFold,
              flat: false,
            ),
          );

    return AnimatedContainer(
      duration: AppMotion.base,
      curve: Curves.easeOut,
      width: width ?? context.sizes.boardColumn,
      decoration: BoxDecoration(
        color: highlighted ? c.selectionFill : (flat ? c.inset : c.surface),
        borderRadius: BorderRadius.circular(context.radii.lg),
        border: border,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          if (itemCount == 0)
            Expanded(child: BoardColumnEmptySlot(highlighted: highlighted))
          else
            Flexible(
              child: ListView.separated(
                key: PageStorageKey('board-column-$label'),
                padding: flat
                    ? EdgeInsets.fromLTRB(s.md, 0, s.md, s.md)
                    : EdgeInsets.fromLTRB(s.sm, s.md, s.sm, s.md),
                itemCount: itemCount,
                itemBuilder: itemBuilder,
                separatorBuilder: (_, _) => SizedBox(height: s.md),
              ),
            ),
        ],
      ),
    );
  }
}

/// A column header's line: the dot, the name, the count, the [side] words
/// and the fold button.
class _HeaderRow extends StatelessWidget {
  const _HeaderRow({
    required this.dot,
    required this.label,
    required this.badge,
    required this.side,
    required this.onFold,
    required this.flat,
  });

  final Widget dot;
  final String label;
  final Widget badge;
  final String? side;
  final VoidCallback? onFold;
  final bool flat;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = context.spacing;
    return LayoutBuilder(
      builder: (context, box) => Row(
        spacing: flat ? s.md : 0,
        children: [
          dot,
          if (!flat) SizedBox(width: s.md),
          if (side case final side?) ...[
            // The count right after the name, the side words filling the rest
            // up to the end; the name keeps most of the room.
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: box.maxWidth * 0.6),
              child: _Label(label, flat: flat),
            ),
            if (!flat) SizedBox(width: s.md),
            badge,
            Expanded(
              child: Text(
                side,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
                style:
                    (flat
                            ? context.typography.bodySm
                            : context.typography.caption)
                        .copyWith(color: c.textSecondary),
              ),
            ),
          ] else ...[
            Expanded(child: _Label(label, flat: flat)),
            if (!flat) SizedBox(width: s.md),
            badge,
          ],
          if (onFold case final fold?) ...[
            if (!flat) SizedBox(width: s.xs),
            AppIconButton(
              icon: flat
                  ? LucideIcons.chevronRight300
                  : LucideIcons.chevronsLeft300,
              tooltip: AppL10n.of(context).boardFoldColumn,
              size: AppIconButtonSize.small,
              onPressed: fold,
            ),
          ],
        ],
      ),
    );
  }
}

/// A column's name, on one line.
class _Label extends StatelessWidget {
  const _Label(this.text, {required this.flat});

  final String text;
  final bool flat;

  @override
  Widget build(BuildContext context) => Text(
    text,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style:
        (flat
                ? context.typography.columnTitle
                : context.typography.bodySmStrong)
            .copyWith(color: context.colors.textPrimary),
  );
}

/// The small status dot at the leading edge of a column header.
class BoardColumnDot extends StatelessWidget {
  const BoardColumnDot(this.color, {super.key, this.size});

  final Color color;

  /// The board's standard dot when null.
  final double? size;

  @override
  Widget build(BuildContext context) {
    final size = this.size ?? context.spacing.md;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}
