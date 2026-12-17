import 'package:flutter/widgets.dart';

import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../domain/value_objects/zentao_list_column.dart';

/// How wide [column] is in a ZenTao list.
double zenTaoListColumnWidth(AppSizes z, ZenTaoListColumn column) =>
    switch (column) {
      ZenTaoListColumn.status => z.listStatus,
      ZenTaoListColumn.severity => z.listSeverity,
      ZenTaoListColumn.priority => z.listPriority,
      ZenTaoListColumn.people => z.listPeople,
      ZenTaoListColumn.type => z.listType,
      ZenTaoListColumn.resolution => z.listResolution,
      ZenTaoListColumn.sprint => z.listSprint,
      ZenTaoListColumn.hours => z.listHours,
      ZenTaoListColumn.due => z.listDue,
      ZenTaoListColumn.updated => z.listUpdated,
    };

/// The least width a list with [columns] needs: the tick, the title at its
/// least, each column, the ⋯, the gaps between them and the row's own
/// padding. Narrower, the list scrolls sideways.
double zenTaoListMinWidth(
  AppSizes z,
  AppSpacing s,
  List<ZenTaoListColumn> columns,
) =>
    z.listTick +
    z.listTitleMin +
    columns.fold(0.0, (w, c) => w + zenTaoListColumnWidth(z, c)) +
    z.listMore +
    s.md * (columns.length + 2) +
    s.md * 2;

/// One line of a ZenTao list's grid: the tick, the title taking what is
/// left, each of [columns] at its width, then the ⋯ — the header and every
/// row line up through it.
class ZenTaoListGridLine extends StatelessWidget {
  const ZenTaoListGridLine({
    super.key,
    required this.columns,
    required this.tick,
    required this.title,
    required this.cells,
    required this.more,
  });

  final List<ZenTaoListColumn> columns;
  final Widget tick;
  final Widget title;

  /// One per column, in [columns]' order.
  final List<Widget> cells;
  final Widget more;

  @override
  Widget build(BuildContext context) {
    final z = context.sizes;
    final s = context.spacing;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: s.md),
      child: Row(
        spacing: s.md,
        children: [
          SizedBox(
            width: z.listTick,
            child: Align(alignment: Alignment.centerLeft, child: tick),
          ),
          Expanded(child: title),
          for (final (i, column) in columns.indexed)
            SizedBox(width: zenTaoListColumnWidth(z, column), child: cells[i]),
          SizedBox(
            width: z.listMore,
            child: Center(child: more),
          ),
        ],
      ),
    );
  }
}
