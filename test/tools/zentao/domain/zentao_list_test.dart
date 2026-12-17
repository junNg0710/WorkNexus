import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/domain/entities/provider_entity.dart';
import 'package:work_nexus/core/domain/entities/ticket.dart';
import 'package:work_nexus/core/domain/value_objects/priority.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/domain/value_objects/ticket_sort.dart';
import 'package:work_nexus/core/domain/value_objects/unified_status.dart';
import 'package:work_nexus/core/domain/value_objects/zentao_task_column.dart';
import 'package:work_nexus/shared/board/domain/usecases/compare_tickets.dart';
import 'package:work_nexus/tools/zentao/domain/usecases/build_zentao_list_bands.dart';
import 'package:work_nexus/tools/zentao/domain/usecases/pick_zentao_list_columns.dart';
import 'package:work_nexus/tools/zentao/domain/usecases/regroup_zentao_list_for_sort.dart';
import 'package:work_nexus/tools/zentao/domain/value_objects/zentao_list_column.dart';
import 'package:work_nexus/tools/zentao/domain/value_objects/zentao_list_group.dart';

Ticket _task(
  String id, {
  String status = 'wait',
  String? who,
  double? left,
  bool parent = false,
  String? due,
  Priority priority = Priority.medium,
}) => Ticket(
  id: id,
  accountId: 'zt',
  projectId: 'p',
  providerType: ProviderType.zentao,
  externalKey: id,
  title: 'Task $id',
  body: '',
  priority: priority,
  status: status == 'closed' ? UnifiedStatus.done : UnifiedStatus.todo,
  providerStatus: status,
  sourceHash: 'h',
  externalType: 'task',
  assignee: who,
  providerEntity: TicketProviderEntity.zentaoTask(
    left: left,
    isParent: parent,
    deadline: due,
  ),
);

List<String> _ids(ZenTaoListBand<String> band) => [
  for (final t in band.tickets) t.id,
];

void main() {
  group('BuildZenTaoListBands', () {
    List<ZenTaoListBand<String>> build(ZenTaoListQuery<String> q) =>
        const BuildZenTaoListBands()(q).bands;
    final columns = [
      ZenTaoListColumnRows(
        column: 'wait',
        tickets: [
          _task('1', who: 'ann', left: 3),
          _task('4', who: 'bo', left: 2, priority: Priority.urgent),
        ],
        more: true,
      ),
      const ZenTaoListColumnRows<String>(
        column: 'doing',
        tickets: [],
        more: false,
      ),
      ZenTaoListColumnRows(
        column: 'closed',
        tickets: [_task('2', status: 'closed', who: 'ann', left: 9)],
        more: false,
      ),
      ZenTaoListColumnRows(
        column: 'pause',
        tickets: [_task('3', left: 1), _task('5', parent: true, left: 7)],
        more: false,
      ),
    ];
    const byPriority = TicketSort(TicketSortField.priority);

    test('by status: one band per column with rows or pages to load', () {
      final bands = build(
        ZenTaoListQuery(
          columns: columns,
          group: ZenTaoListGroup.status,
          sort: byPriority,
        ),
      );
      expect([for (final b in bands) b.column], ['wait', 'closed', 'pause']);
      expect(_ids(bands.first), ['4', '1']);
      expect(bands.first.more, isTrue);
      // Open tasks only; a parent's hours are its subtasks'.
      expect(bands.first.hoursLeft, 5);
      expect(bands[1].hoursLeft, 0);
      expect(bands.last.hoursLeft, 1);
    });

    test('by assignee: open tickets under each person, nobody last', () {
      final bands = build(
        ZenTaoListQuery(
          columns: columns,
          group: ZenTaoListGroup.assignee,
          sort: byPriority,
        ),
      );
      expect([for (final b in bands) b.person], ['ann', 'bo', null]);
      // The closed task 2 is left out.
      expect(_ids(bands.first), ['1']);
      // Equals keep the board's tie-break: newest first.
      expect(_ids(bands.last), ['5', '3']);
    });

    test(
      'ungrouped by status: the board column order, newest first within',
      () {
        final bands = build(
          ZenTaoListQuery(
            columns: columns,
            group: ZenTaoListGroup.none,
            sort: const TicketSort(TicketSortField.status),
          ),
        );
        expect(bands, hasLength(1));
        expect(_ids(bands.single), ['4', '1', '2', '5', '3']);
      },
    );

    test('by due date: soonest first, none last', () {
      final bands = build(
        ZenTaoListQuery(
          columns: [
            ZenTaoListColumnRows(
              column: 'wait',
              tickets: [
                _task('1'),
                _task('2', due: '2026-12-20'),
                _task('3', due: '2026-12-18'),
              ],
              more: false,
            ),
          ],
          group: ZenTaoListGroup.none,
          sort: const TicketSort(TicketSortField.due),
        ),
      );
      expect(_ids(bands.single), ['3', '2', '1']);
      final latest = build(
        ZenTaoListQuery(
          columns: [
            ZenTaoListColumnRows(
              column: 'wait',
              tickets: [
                _task('1'),
                _task('2', due: '2026-12-20'),
                _task('3', due: '2026-12-18'),
              ],
              more: false,
            ),
          ],
          group: ZenTaoListGroup.none,
          sort: const TicketSort(TicketSortField.due, descending: true),
        ),
      );
      // Latest first; one with no due day stays last.
      expect(_ids(latest.single), ['2', '3', '1']);
    });

    test('a board never orders by status: that order falls back to '
        'priority there', () {
      expect(
        boardSortOf(const TicketSort(TicketSortField.status)),
        const TicketSort(TicketSortField.priority),
      );
      const due = TicketSort(TicketSortField.due, descending: true);
      expect(boardSortOf(due), due);
    });

    test('ungrouped, the first view with pages left loads next; by person, '
        'never a quiet one', () {
      final rows = [
        const ZenTaoListColumnRows<Enum>(
          column: ZenTaoTaskColumn.closed,
          tickets: [],
          more: true,
        ),
        const ZenTaoListColumnRows<Enum>(
          column: ZenTaoTaskColumn.paused,
          tickets: [],
          more: true,
        ),
      ];
      ZenTaoList<Enum> list(ZenTaoListGroup group) =>
          const BuildZenTaoListBands()(
            ZenTaoListQuery(columns: rows, group: group, sort: byPriority),
          );
      expect(list(ZenTaoListGroup.none).pending, ZenTaoTaskColumn.closed);
      expect(list(ZenTaoListGroup.assignee).pending, ZenTaoTaskColumn.paused);
    });

    test('nothing at all gives no band', () {
      expect(
        build(
          const ZenTaoListQuery<String>(
            columns: [],
            group: ZenTaoListGroup.none,
            sort: byPriority,
          ),
        ),
        isEmpty,
      );
    });
  });

  group('PickZenTaoListColumns', () {
    const pick = PickZenTaoListColumns();
    List<ZenTaoListColumn> shown(
      List<({ZenTaoListColumn column, bool shown})> c,
    ) => [
      for (final x in c)
        if (x.shown) x.column,
    ];

    test('bugs at 1132 wide, by status: no Status, Type or-later columns', () {
      expect(
        shown(
          pick(
            statusRoom: 150,
            bugs: true,
            room: 1132,
            group: ZenTaoListGroup.status,
          ),
        ),
        [
          ZenTaoListColumn.severity,
          ZenTaoListColumn.priority,
          ZenTaoListColumn.people,
          ZenTaoListColumn.resolution,
          ZenTaoListColumn.due,
          ZenTaoListColumn.updated,
        ],
      );
    });

    test('ungrouped, Status shows and takes room from the rest', () {
      final columns = shown(
        pick(
          statusRoom: 150,
          bugs: true,
          room: 1132,
          group: ZenTaoListGroup.none,
        ),
      );
      expect(columns.first, ZenTaoListColumn.status);
      // 1132 - 150 is under Updated's 1000.
      expect(columns, isNot(contains(ZenTaoListColumn.updated)));
    });

    test("the reader's choice wins over the width", () {
      final columns = shown(
        pick(
          statusRoom: 150,
          bugs: false,
          room: 700,
          group: ZenTaoListGroup.assignee,
          overrides: const {
            ZenTaoListColumn.hours: true,
            ZenTaoListColumn.due: false,
          },
        ),
      );
      expect(columns, [
        ZenTaoListColumn.status,
        ZenTaoListColumn.priority,
        ZenTaoListColumn.people,
        ZenTaoListColumn.hours,
      ]);
    });
  });

  group('RegroupZenTaoListForSort', () {
    const regroup = RegroupZenTaoListForSort();

    test(
      'ordering by status sets status grouping aside, then puts it back',
      () {
        final loose = regroup((
          group: ZenTaoListGroup.status,
          loose: false,
        ), TicketSortField.status);
        expect(loose, (group: ZenTaoListGroup.none, loose: true));
        expect(regroup(loose, TicketSortField.priority), (
          group: ZenTaoListGroup.status,
          loose: false,
        ));
      },
    );

    test('a grouping the reader picked stays', () {
      const byPerson = (group: ZenTaoListGroup.assignee, loose: false);
      expect(regroup(byPerson, TicketSortField.status), byPerson);
      expect(regroup(byPerson, TicketSortField.due), byPerson);
    });
  });
}
