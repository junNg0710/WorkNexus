import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/domain/value_objects/ticket_sort.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/chat_colors.dart';
import '../../../../core/widgets/hover_surface.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/board/presentation/providers/board_sort_provider.dart';
import '../../../../shared/board/presentation/widgets/board_sort_button.dart';
import '../../domain/value_objects/zentao_list_column.dart';
import '../../domain/value_objects/zentao_sort_fields.dart';
import '../widgets/zentao_select_cell.dart';
import 'zentao_list_grid.dart';

/// What [column] is called at the head of a list.
String zenTaoListColumnLabel(AppL10n l, ZenTaoListColumn column) =>
    switch (column) {
      ZenTaoListColumn.status => l.status,
      ZenTaoListColumn.severity => l.severity,
      ZenTaoListColumn.priority => l.priority,
      ZenTaoListColumn.people => l.listColumnPeople,
      ZenTaoListColumn.type => l.fieldType,
      ZenTaoListColumn.resolution => l.resolution,
      ZenTaoListColumn.sprint => l.listColumnSprint,
      ZenTaoListColumn.hours => l.listColumnHours,
      ZenTaoListColumn.due => l.listColumnDue,
      ZenTaoListColumn.updated => l.updated,
    };

/// The order a click on [column]'s heading picks; null for a column the list
/// cannot be ordered by.
TicketSortField? _sortOf(ZenTaoListColumn column) => switch (column) {
  ZenTaoListColumn.status => TicketSortField.status,
  ZenTaoListColumn.severity => TicketSortField.severity,
  ZenTaoListColumn.priority => TicketSortField.priority,
  ZenTaoListColumn.people => TicketSortField.assignee,
  ZenTaoListColumn.resolution => TicketSortField.resolution,
  ZenTaoListColumn.hours => TicketSortField.left,
  ZenTaoListColumn.due => TicketSortField.due,
  ZenTaoListColumn.updated => TicketSortField.updated,
  ZenTaoListColumn.type || ZenTaoListColumn.sprint => null,
};

/// The head of a ZenTao list, above its scrolling rows: a tick that picks
/// every row shown, then each column's name; a click on one the list can be
/// ordered by orders it, a second turns the order round.
class ZenTaoListHeader extends ConsumerWidget {
  const ZenTaoListHeader({
    super.key,
    required this.bugs,
    required this.columns,
    required this.rows,
  });

  final bool bugs;
  final List<ZenTaoListColumn> columns;

  /// Every row shown, for the tick.
  final List<Ticket> rows;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppL10n.of(context);
    final c = context.colors;
    final sortable = zenTaoSortFields(bugs: bugs, list: true).toSet();
    TicketSortField? can(TicketSortField? f) =>
        f != null && sortable.contains(f) ? f : null;
    return Container(
      height: context.sizes.listHeader,
      decoration: BoxDecoration(
        color: context.chatColors.canvas,
        border: Border(bottom: BorderSide(color: c.border)),
      ),
      child: ZenTaoListGridLine(
        columns: columns,
        tick: ZenTaoSelectAllCell(rows: rows, bugs: bugs, small: true),
        title: Row(
          spacing: context.spacing.xl,
          children: [
            _Heading(label: l.tableColumnId, field: TicketSortField.id),
            _Heading(label: l.tableColumnTitle, field: TicketSortField.title),
          ],
        ),
        cells: [
          for (final column in columns)
            _Heading(
              label: zenTaoListColumnLabel(l, column),
              field: can(_sortOf(column)),
            ),
        ],
        more: const SizedBox.shrink(),
      ),
    );
  }
}

/// One column's name; with a [field], a button ordering the list by it,
/// in full ink with its direction while it does.
class _Heading extends ConsumerWidget {
  const _Heading({required this.label, this.field});

  final String label;
  final TicketSortField? field;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final style = context.typography.listHeader;
    final field = this.field;
    final text = Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      softWrap: false,
    );
    if (field == null) {
      return DefaultTextStyle.merge(
        style: style.copyWith(color: c.textSecondary),
        child: Align(alignment: Alignment.centerLeft, child: text),
      );
    }
    final sort = ref.watch(boardSortProvider);
    final on = sort.field == field;
    final ink = on ? c.textPrimary : c.textSecondary;
    // Down while the order runs the way the field starts, as the Sort
    // button shows it; up once turned round.
    final down = sort.descending == field.startsDescending;
    final l = AppL10n.of(context);
    // As wide as its name and arrow, running into the gap after its column
    // when that is narrower (Priority ⌄), as the design's headings do.
    return OverflowBox(
      alignment: Alignment.centerLeft,
      fit: OverflowBoxFit.deferToChild,
      minWidth: 0,
      maxWidth: double.infinity,
      child: HoverSurface(
        onTap: () => ref.read(boardSortProvider.notifier).sortBy(field),
        semanticLabel: l.listSortBy(boardSortLabel(l, field)),
        selected: on,
        height: context.sizes.controlSm,
        borderRadius: BorderRadius.circular(context.radii.xs),
        child: DefaultTextStyle.merge(
          style: style.copyWith(color: ink),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: context.spacing.xs,
            children: [
              text,
              if (on)
                Icon(
                  down ? LucideIcons.chevronDown300 : LucideIcons.chevronUp300,
                  size: context.sizes.iconSm,
                  color: ink,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
