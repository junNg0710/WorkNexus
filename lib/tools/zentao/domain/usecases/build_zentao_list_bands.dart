import '../../../../core/domain/entities/provider_entity.dart';
import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/domain/usecases/describe_ticket_flow.dart';
import '../../../../core/domain/value_objects/ticket_sort.dart';
import '../../../../shared/board/domain/usecases/compare_tickets.dart';
import '../value_objects/zentao_list_group.dart';
import '../value_objects/zentao_quiet_columns.dart';
import 'list_zentao_ticket_people.dart';

/// One status column of the board as the list reads it: its tickets (after
/// the board's filters) and whether its view has pages it has not loaded.
class ZenTaoListColumnRows<C> {
  const ZenTaoListColumnRows({
    required this.column,
    required this.tickets,
    required this.more,
  });

  final C column;
  final List<Ticket> tickets;
  final bool more;
}

/// A run of the list's rows under one heading: a status ([column]), a
/// person ([person], null for nobody) or, ungrouped, everything.
class ZenTaoListBand<C> {
  const ZenTaoListBand({
    required this.group,
    required this.tickets,
    required this.hoursLeft,
    this.column,
    this.person,
    this.more = false,
  });

  final ZenTaoListGroup group;
  final C? column;
  final String? person;
  final List<Ticket> tickets;

  /// A status band whose view has pages left to load.
  final bool more;

  /// The hours left on its open tasks (a parent's are its subtasks').
  final double hoursLeft;
}

class ZenTaoListQuery<C> {
  const ZenTaoListQuery({
    required this.columns,
    required this.group,
    required this.sort,
  });

  /// The board's status columns in their order.
  final List<ZenTaoListColumnRows<C>> columns;
  final ZenTaoListGroup group;
  final TicketSort sort;
}

/// A list laid out: its [bands], every row they hold in order (for the
/// selection), and, when the rows are not grouped by status, the column
/// whose view loads next at the list's end ([pending]).
class ZenTaoList<C> {
  const ZenTaoList({required this.bands, required this.tickets, this.pending});

  final List<ZenTaoListBand<C>> bands;
  final List<Ticket> tickets;
  final C? pending;
}

/// The list's bands: one per status that has tickets or pages to load, one
/// per person holding an open ticket (nobody last), or one for everything.
/// Rows follow [ZenTaoListQuery.sort]; by status, in the board's column
/// order. Grouped by person the list holds open tickets only, so the views
/// of quiet statuses are never the next to load.
class BuildZenTaoListBands {
  const BuildZenTaoListBands({
    this.describe = const DescribeTicketFlow(),
    this.people = const ListZenTaoTicketPeople(),
  });

  final DescribeTicketFlow describe;
  final ListZenTaoTicketPeople people;

  ZenTaoList<C> call<C>(ZenTaoListQuery<C> q) {
    final bands = _bands(q);
    final byPerson = q.group == ZenTaoListGroup.assignee;
    return ZenTaoList(
      bands: bands,
      tickets: [for (final b in bands) ...b.tickets],
      pending: q.columns
          .where(
            (c) =>
                c.more && !(byPerson && zenTaoQuietColumns.contains(c.column)),
          )
          .firstOrNull
          ?.column,
    );
  }

  List<ZenTaoListBand<C>> _bands<C>(ZenTaoListQuery<C> q) {
    final rank = <String, int>{
      for (final (i, col) in q.columns.indexed)
        for (final t in col.tickets) t.id: i,
    };
    final compare = q.sort.field == TicketSortField.status
        ? (Ticket a, Ticket b) {
            final c = (rank[a.id] ?? 0).compareTo(rank[b.id] ?? 0);
            if (c != 0) return q.sort.descending ? -c : c;
            return compareByIdDesc(a, b);
          }
        : boardComparator(q.sort);
    List<Ticket> sorted(Iterable<Ticket> tickets) =>
        [...tickets]..sort(compare);
    final all = [for (final col in q.columns) ...col.tickets];

    switch (q.group) {
      case ZenTaoListGroup.status:
        return [
          for (final col in q.columns)
            if (col.tickets.isNotEmpty || col.more)
              ZenTaoListBand(
                group: q.group,
                column: col.column,
                tickets: sorted(col.tickets),
                more: col.more,
                hoursLeft: _hoursLeft(col.tickets),
              ),
        ];
      case ZenTaoListGroup.assignee:
        final byPerson = <String?, List<Ticket>>{};
        for (final t in all) {
          if (!_open(t)) continue;
          final who = people.roles(t).first.handle;
          byPerson.putIfAbsent(who, () => []).add(t);
        }
        // Named people in order, nobody last.
        final runs = byPerson.entries.toList()
          ..sort(
            (a, b) => switch ((a.key, b.key)) {
              (null, null) => 0,
              (null, _) => 1,
              (_, null) => -1,
              (final x?, final y?) => x.compareTo(y),
            },
          );
        return [
          for (final MapEntry(key: who, value: tickets) in runs)
            ZenTaoListBand(
              group: q.group,
              person: who,
              tickets: sorted(tickets),
              hoursLeft: _hoursLeft(tickets),
            ),
        ];
      case ZenTaoListGroup.none:
        return [
          if (all.isNotEmpty)
            ZenTaoListBand(
              group: q.group,
              tickets: sorted(all),
              hoursLeft: _hoursLeft(all),
            ),
        ];
    }
  }

  bool _open(Ticket t) => describe(t)?.open ?? true;

  double _hoursLeft(List<Ticket> tickets) => tickets.fold(
    0,
    (sum, t) => switch (t.providerEntity) {
      ZenTaoTaskEntity(:final left?, isParent: false) when _open(t) =>
        sum + left,
      _ => sum,
    },
  );
}
