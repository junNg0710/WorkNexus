import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/domain/value_objects/provider_type.dart';
import '../../../../core/domain/value_objects/zentao_board_status.dart';
import '../../../../core/domain/value_objects/zentao_bug_column.dart';
import '../../../../core/usecase/usecase.dart';
import '../../../../shared/board/domain/usecases/compare_tickets.dart';
import '../../../../shared/board/domain/usecases/filter_tickets.dart';
import 'is_due_this_week.dart';

class ZenTaoBugBoardColumn {
  const ZenTaoBugBoardColumn({required this.column, required this.tickets});

  final ZenTaoBugColumn column;
  final List<Ticket> tickets;

  int get count => tickets.length;
}

class ZenTaoBugBoardModel {
  const ZenTaoBugBoardModel({required this.columns});

  final List<ZenTaoBugBoardColumn> columns;

  int get total => columns.fold(0, (sum, col) => sum + col.count);

  ZenTaoBugBoardColumn column(ZenTaoBugColumn column) =>
      columns.firstWhere((c) => c.column == column);
}

class BuildZenTaoBugBoard extends UseCase<ZenTaoBugBoardModel, BoardQuery> {
  const BuildZenTaoBugBoard({
    this.filter = const FilterTickets(),
    this.includeClosed = true,
    this.isDueThisWeek = const IsDueThisWeek(),
    this.dueThisWeekOnly = false,
  });

  final FilterTickets filter;
  final IsDueThisWeek isDueThisWeek;

  /// Only the bugs due by the end of this week and still open.
  final bool dueThisWeekOnly;

  /// Whether the board has a Closed column (the All tab) — without it (the
  /// Unclosed tab) closed bugs are left off the board.
  final bool includeClosed;

  @override
  ZenTaoBugBoardModel call(BoardQuery q) {
    final byColumn = <ZenTaoBugColumn, List<Ticket>>{
      for (final column in ZenTaoBugColumn.columns) column: <Ticket>[],
    };
    for (final ticket in filter(q)) {
      if (!_isZenTaoBug(ticket)) continue;
      if (dueThisWeekOnly && !isDueThisWeek(ticket, now: q.now)) continue;
      byColumn[zentaoBugColumnFor(ticket)]!.add(ticket);
    }
    return ZenTaoBugBoardModel(
      columns: [
        for (final column in ZenTaoBugColumn.columns)
          if (includeClosed || column != ZenTaoBugColumn.closed)
            ZenTaoBugBoardColumn(
              column: column,
              tickets: byColumn[column]!..sort(boardComparator(q.sort)),
            ),
      ],
    );
  }
}

bool _isZenTaoBug(Ticket ticket) =>
    ticket.providerType == ProviderType.zentao &&
    (ticket.externalType ?? '').toLowerCase() == 'bug';
