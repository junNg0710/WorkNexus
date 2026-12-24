import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_check_mark.dart';
import '../../../../core/widgets/hover_surface.dart';
import '../../../../l10n/app_localizations.dart';
import '../providers/zentao_selection_providers.dart';

/// The tick box leading a ZenTao list row (and its header), picking the row
/// for a bulk action. Its own tap target, so ticking never opens the ticket.
class ZenTaoSelectCell extends StatelessWidget {
  const ZenTaoSelectCell({
    super.key,
    required this.checked,
    required this.onTap,
    required this.label,
    this.small = false,
  });

  final bool checked;
  final VoidCallback onTap;

  /// The smaller mark, for a board card.
  final bool small;

  /// Accessible name: what ticking it does.
  final String label;

  @override
  Widget build(BuildContext context) {
    return HoverSurface(
      onTap: onTap,
      selected: checked,
      semanticLabel: label,
      borderRadius: BorderRadius.circular(context.radii.xs),
      padding: EdgeInsets.all(context.spacing.xxs),
      child: AppCheckMark(checked: checked, small: small),
    );
  }
}

/// The header's tick box: ticks every row on screen ([rows]), or unticks them
/// once all are.
class ZenTaoSelectAllCell extends ConsumerWidget {
  const ZenTaoSelectAllCell({
    super.key,
    required this.rows,
    required this.bugs,
    this.small = false,
  });

  final List<Ticket> rows;
  final bool bugs;

  /// The smaller mark, as on a 2.0 list's rows.
  final bool small;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selection = zentaoSelectionProvider(bugs);
    final ticked = ref.watch(selection);
    return ZenTaoSelectCell(
      checked: rows.isNotEmpty && rows.every((t) => ticked.contains(t.id)),
      label: AppL10n.of(context).zentaoSelectAllRows,
      small: small,
      onTap: () =>
          ref.read(selection.notifier).toggleAll(rows.map((t) => t.id)),
    );
  }
}
