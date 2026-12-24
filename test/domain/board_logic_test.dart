import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/domain/entities/account.dart';
import 'package:work_nexus/core/domain/entities/provider_entity.dart';
import 'package:work_nexus/core/domain/entities/ticket.dart';
import 'package:work_nexus/core/domain/value_objects/priority.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/domain/value_objects/unified_status.dart';
import 'package:work_nexus/core/domain/value_objects/zentao_bug_column.dart';
import 'package:work_nexus/core/domain/value_objects/zentao_task_column.dart';
import 'package:work_nexus/shared/board/domain/entities/filter_state.dart';
import 'package:work_nexus/shared/board/domain/usecases/build_board.dart';
import 'package:work_nexus/shared/board/domain/usecases/filter_tickets.dart';
import 'package:work_nexus/shared/board/domain/value_objects/saved_view.dart';
import 'package:work_nexus/tools/zentao/domain/usecases/build_zentao_bug_board.dart';
import 'package:work_nexus/tools/zentao/domain/usecases/build_zentao_task_board.dart';
import 'package:work_nexus/tools/zentao/domain/value_objects/zentao_bug_stream.dart';

Ticket _t({
  required String id,
  String account = 'ghP',
  String project = 'p1',
  ProviderType provider = ProviderType.github,
  String key = '1',
  UnifiedStatus status = UnifiedStatus.todo,
  String providerStatus = '',
  Priority priority = Priority.medium,
  String title = 'Title',
  List<String> labels = const [],
  DateTime? updated,
  int? severity,
  String? assignee,
}) {
  return Ticket(
    id: id,
    accountId: account,
    projectId: project,
    providerType: provider,
    externalKey: key,
    title: title,
    body: '',
    priority: priority,
    status: status,
    providerStatus: providerStatus,
    sourceHash: 'h',
    labels: labels,
    severity: severity,
    updatedAt: updated,
    assignee: assignee,
  );
}

Ticket _ztBug({
  required String id,
  required String providerStatus,
  String? resolution,
  UnifiedStatus status = UnifiedStatus.todo,
  int? severity,
}) {
  return _t(
    id: id,
    account: 'ztB',
    provider: ProviderType.zentao,
    key: id,
    status: status,
    providerStatus: providerStatus,
    labels: [if (resolution != null) 'resolution:$resolution'],
    severity: severity,
  ).copyWith(externalType: 'Bug');
}

Ticket _ztTask({
  required String id,
  required String providerStatus,
  UnifiedStatus status = UnifiedStatus.todo,
}) {
  return _t(
    id: id,
    account: 'ztB',
    provider: ProviderType.zentao,
    key: id,
    status: status,
    providerStatus: providerStatus,
  ).copyWith(externalType: 'Task');
}

BoardQuery _q(
  List<Ticket> tickets,
  FilterState filter, {
  Map<String, String>? accountWorkspace,
  DateTime? now,
  Map<String, Account>? accounts,
}) {
  return BoardQuery(
    tickets: tickets,
    filter: filter,
    accountWorkspace:
        accountWorkspace ?? {'ghP': 'personal', 'ghA': 'compA', 'ztB': 'compB'},
    now: now ?? DateTime(2026, 7, 17, 12),
    accounts: accounts ?? const {},
  );
}

void main() {
  const filter = FilterTickets();

  group('FilterTickets', () {
    test('workspace scope excludes other workspaces', () {
      final tickets = [_t(id: 'a'), _t(id: 'b', account: 'ghA')];
      final out = filter(_q(tickets, const FilterState(workspaceId: 'compA')));
      expect(out.map((t) => t.id), ['b']);
    });

    test('provider filter', () {
      final tickets = [
        _t(id: 'a'),
        _t(id: 'b', provider: ProviderType.zentao, account: 'ztB'),
      ];
      final out = filter(
        _q(tickets, const FilterState(providers: {ProviderType.zentao})),
      );
      expect(out.map((t) => t.id), ['b']);
    });

    test('status + priority filters combine', () {
      final tickets = [
        _t(id: 'a', status: UnifiedStatus.done, priority: Priority.low),
        _t(id: 'b', status: UnifiedStatus.done, priority: Priority.urgent),
        _t(id: 'c', priority: Priority.urgent),
      ];
      final out = filter(
        _q(
          tickets,
          const FilterState(
            statuses: {UnifiedStatus.done},
            priorities: {Priority.urgent},
          ),
        ),
      );
      expect(out.map((t) => t.id), ['b']);
    });

    test('search matches a title or an ID, nothing else', () {
      final tickets = [
        _t(id: 'a', title: 'Fix websocket reconnect'),
        _t(id: 'b', title: 'Add shortcuts', labels: ['enhancement']),
        _t(id: 'c', key: 'SILVER-142', title: 'Payments'),
        _t(id: 'd', key: '88', title: 'Lỗi đăng nhập'),
      ];
      List<String> hits(String search) => filter(
        _q(tickets, FilterState(search: search)),
      ).map((t) => t.id).toList();
      expect(hits('WEBSOCKET'), ['a']);
      expect(hits('silver-142'), ['c']);
      expect(hits('#88'), ['d']);
      // Without its accents, as typed on a keyboard without them.
      expect(hits('loi dang'), ['d']);
      // A label is not the title.
      expect(hits('enhancement'), isEmpty);
    });

    test('severity filter keeps only matching severities', () {
      final tickets = [
        _ztBug(id: 'crit', providerStatus: 'active', severity: 1),
        _ztBug(id: 'minor', providerStatus: 'active', severity: 3),
      ];
      final out = filter(_q(tickets, const FilterState(severities: {1})));
      expect(out.map((t) => t.id), ['crit']);
    });

    test('assignee filter matches names and unassigned via empty sentinel', () {
      final tickets = [
        _ztBug(
          id: 'mine',
          providerStatus: 'active',
        ).copyWith(assignee: 'Thanh'),
        _ztBug(id: 'none', providerStatus: 'active'),
      ];
      expect(
        filter(
          _q(tickets, const FilterState(assignees: {'Thanh'})),
        ).map((t) => t.id),
        ['mine'],
      );
      expect(
        filter(
          _q(tickets, const FilterState(assignees: {''})),
        ).map((t) => t.id),
        ['none'],
      );
    });

    test(
      'my-tickets filter keeps bugs I resolved or opened but no longer own',
      () {
        // ZenTao reassigns a bug to the reporter on resolve, so a bug I resolved
        // is assigned to someone else — the "my tickets" (assignee=me) filter must
        // still include it via resolvedByHandle/openedByHandle.
        final resolvedByMe =
            _ztBug(
              id: 'resolved-by-me',
              providerStatus: 'resolved',
              resolution: 'fixed',
            ).copyWith(
              assignee: 'reporter',
              providerEntity: const ZenTaoBugEntity(resolvedByHandle: 'thanh'),
            );
        final openedByMe = _ztBug(id: 'opened-by-me', providerStatus: 'active')
            .copyWith(
              assignee: 'someoneelse',
              providerEntity: const ZenTaoBugEntity(openedByHandle: 'thanh'),
            );
        final theirs = _ztBug(id: 'theirs', providerStatus: 'active').copyWith(
          assignee: 'someoneelse',
          providerEntity: const ZenTaoBugEntity(
            resolvedByHandle: 'someoneelse',
            openedByHandle: 'someoneelse',
          ),
        );
        final out = filter(
          _q([
            resolvedByMe,
            openedByMe,
            theirs,
          ], const FilterState(assignees: {'thanh'})),
        );
        expect(out.map((t) => t.id), ['resolved-by-me', 'opened-by-me']);
      },
    );

    test('reviewer filter matches GitLab merge request reviewers', () {
      final tickets = [
        _t(
          id: 'needs-review',
          provider: ProviderType.gitlab,
          account: 'gl',
        ).copyWith(
          externalType: 'MergeRequest',
          providerEntity: const GitLabItemEntity(reviewers: ['Thanh']),
        ),
        _t(
          id: 'other-reviewer',
          provider: ProviderType.gitlab,
          account: 'gl',
        ).copyWith(
          externalType: 'MergeRequest',
          providerEntity: const GitLabItemEntity(reviewers: ['Terry']),
        ),
      ];

      expect(
        filter(
          _q(
            tickets,
            const FilterState(reviewers: {'Thanh'}),
            accountWorkspace: {'gl': 'compA'},
          ),
        ).map((t) => t.id),
        ['needs-review'],
      );
    });

    test('bug type + resolution filters read the provider entity', () {
      final tickets = [
        _ztBug(
          id: 'code',
          providerStatus: 'active',
        ).copyWith(providerEntity: const ZenTaoBugEntity(bugType: 'codeerror')),
        _ztBug(
          id: 'cfg',
          providerStatus: 'active',
        ).copyWith(providerEntity: const ZenTaoBugEntity(bugType: 'config')),
        _ztBug(
          id: 'fixed',
          providerStatus: 'resolved',
          resolution: 'fixed',
        ).copyWith(providerEntity: const ZenTaoBugEntity(resolution: 'fixed')),
      ];
      expect(
        filter(
          _q(tickets, const FilterState(bugTypes: {'codeerror'})),
        ).map((t) => t.id),
        ['code'],
      );
      expect(
        filter(
          _q(tickets, const FilterState(resolutions: {'fixed'})),
        ).map((t) => t.id),
        ['fixed'],
      );
    });

    test('ZenTao status matches the board column a bug or task sits in', () {
      final tickets = [
        _ztBug(id: 'open', providerStatus: 'active'),
        _ztBug(id: 'fixed', providerStatus: 'resolved', resolution: 'fixed'),
        _ztBug(id: 'dup', providerStatus: 'resolved', resolution: 'duplicate'),
        _ztTask(id: 'done', providerStatus: 'done'),
        _t(id: 'gh'),
      ];
      expect(
        filter(
          _q(
            tickets,
            const FilterState(zentaoStatuses: {'resolvedVerify', 'doneVerify'}),
          ),
        ).map((t) => t.id),
        ['fixed', 'done'],
      );
    });

    test('resolver, reporter and confirmation narrow ZenTao bugs only', () {
      Ticket bug(String id, {String? by, String? opened, int? confirmed}) =>
          _ztBug(id: id, providerStatus: 'resolved').copyWith(
            providerEntity: TicketProviderEntity.zentaoBug(
              resolvedBy: by,
              openedBy: opened,
              confirmed: confirmed,
            ),
          );
      final tickets = [
        bug('a', by: 'Thanh', opened: 'Ryan', confirmed: 1),
        bug('b', by: 'Luci', opened: 'Ryan', confirmed: 0),
        bug('c', opened: 'Cat'),
        _t(id: 'gh'),
      ];
      List<String> ids(FilterState f) =>
          filter(_q(tickets, f)).map((t) => t.id).toList();
      expect(ids(const FilterState(resolvers: {'Thanh'})), ['a']);
      expect(ids(const FilterState(reporters: {'Ryan'})), ['a', 'b']);
      expect(ids(const FilterState(confirmations: {'0'})), ['b', 'c']);
      expect(
        ids(const FilterState(reporters: {'Ryan'}, confirmations: {'1'})),
        ['a'],
      );
    });

    test('module narrows to the ZenTao bugs in the picked modules', () {
      Ticket bug(String id, String? module) =>
          _ztBug(id: id, providerStatus: 'active').copyWith(
            providerEntity: TicketProviderEntity.zentaoBug(module: module),
          );
      final tickets = [
        bug('live', '12'),
        bug('share', '13'),
        bug('none', '0'),
        bug('unknown', null),
        _t(id: 'gh'),
      ];
      List<String> ids(FilterState f) =>
          filter(_q(tickets, f)).map((t) => t.id).toList();
      expect(ids(const FilterState(modules: {'12'})), ['live']);
      expect(ids(const FilterState(modules: {'12', '13'})), ['live', 'share']);
      expect(ids(const FilterState()), hasLength(5));
      expect(const FilterState(modules: {'12'}).activeTokenCount, 1);
    });

    test('assignee, resolver and reporter pass a ticket when any matches', () {
      Ticket bug(String id, {String? to, String? by, String? opened}) =>
          _ztBug(id: id, providerStatus: 'active').copyWith(
            assignee: to,
            providerEntity: TicketProviderEntity.zentaoBug(
              resolvedBy: by,
              openedBy: opened,
            ),
          );
      final tickets = [
        bug('x', to: 'thanh', opened: 'Ryan'),
        bug('y', by: 'Luci', opened: 'Cat'),
        bug('z', to: 'bob', opened: 'Cat'),
      ];
      List<String> ids(FilterState f) =>
          filter(_q(tickets, f)).map((t) => t.id).toList();
      expect(
        ids(const FilterState(assignees: {'thanh'}, resolvers: {'Luci'})),
        ['x', 'y'],
      );
      expect(ids(const FilterState(assignees: {'thanh'}, reporters: {'Cat'})), [
        'x',
        'y',
        'z',
      ]);
      // Other filters still narrow what the people let through.
      expect(
        ids(
          const FilterState(
            assignees: {'thanh'},
            reporters: {'Cat'},
            search: 'nothing-matches-this',
          ),
        ),
        isEmpty,
      );
    });

    test('saved view: mine = todo + inprogress', () {
      final tickets = [
        _t(id: 'a'),
        _t(id: 'b', status: UnifiedStatus.inprogress),
        _t(id: 'c', status: UnifiedStatus.done),
      ];
      final out = filter(
        _q(tickets, const FilterState(savedView: SavedView.mine)),
      );
      expect(out.map((t) => t.id), ['a', 'b']);
    });

    test(
      'saved view: mine with account excludes tickets assigned to others',
      () {
        const myAccount = Account(
          id: 'acc1',
          handle: 'sonvu',
          workspaceId: 'compB',
          providerType: ProviderType.zentao,
        );
        final tickets = [
          _t(
            id: 'mine1',
            account: 'acc1',
            assignee: 'sonvu',
            provider: ProviderType.zentao,
          ),
          _t(
            id: 'other',
            account: 'acc1',
            assignee: 'junng',
            provider: ProviderType.zentao,
          ),
          _t(id: 'unassigned', account: 'acc1', provider: ProviderType.zentao),
          _t(
            id: 'mineDone',
            account: 'acc1',
            assignee: 'sonvu',
            status: UnifiedStatus.done,
            providerStatus: 'closed',
            provider: ProviderType.zentao,
          ),
        ];
        final out = filter(
          _q(
            tickets,
            const FilterState(savedView: SavedView.mine),
            accounts: {'acc1': myAccount},
          ),
        );
        expect(out.map((t) => t.id), ['mine1']);
      },
    );

    test('saved view: today keeps only recently-updated', () {
      final now = DateTime(2026, 7, 17, 12);
      final tickets = [
        _t(id: 'fresh', updated: now.subtract(const Duration(hours: 2))),
        _t(id: 'stale', updated: now.subtract(const Duration(days: 3))),
        _t(id: 'never'),
      ];
      final out = filter(
        _q(tickets, const FilterState(savedView: SavedView.today), now: now),
      );
      expect(out.map((t) => t.id), ['fresh']);
    });
  });

  group('BuildBoard', () {
    test('groups into six ordered columns with correct counts', () {
      final tickets = [
        _t(id: 'a'),
        _t(id: 'b'),
        _t(id: 'c', status: UnifiedStatus.done),
      ];
      final board = const BuildBoard()(_q(tickets, const FilterState()));
      expect(board.columns.map((c) => c.status), UnifiedStatus.columns);
      expect(board.total, 3);
      final todo = board.columns.firstWhere(
        (c) => c.status == UnifiedStatus.todo,
      );
      expect(todo.count, 2);
    });

    test('sorts a column by priority (urgent first)', () {
      final tickets = [
        _t(id: 'low', priority: Priority.low),
        _t(id: 'urgent', priority: Priority.urgent),
        _t(id: 'med'),
      ];
      final board = const BuildBoard()(_q(tickets, const FilterState()));
      final todo = board.columns.firstWhere(
        (c) => c.status == UnifiedStatus.todo,
      );
      expect(todo.tickets.map((t) => t.id), ['urgent', 'med', 'low']);
    });
  });

  group('BuildZenTaoBugBoard', () {
    test('groups ZenTao bugs into native bug workflow columns', () {
      final tickets = [
        _ztBug(
          id: 'new',
          providerStatus: 'active',
          status: UnifiedStatus.inbox,
        ),
        _ztBug(id: 'confirmed', providerStatus: 'active'),
        _ztBug(
          id: 'fixed',
          providerStatus: 'resolved',
          resolution: 'fixed',
          status: UnifiedStatus.review,
        ),
        _ztBug(
          id: 'postponed',
          providerStatus: 'resolved',
          resolution: 'postponed',
          status: UnifiedStatus.review,
        ),
        _ztBug(
          id: 'nonfix',
          providerStatus: 'resolved',
          resolution: 'willnotfix',
          status: UnifiedStatus.review,
        ),
        _ztBug(
          id: 'closed',
          providerStatus: 'closed',
          resolution: 'fixed',
          status: UnifiedStatus.done,
        ),
        _t(id: 'not-bug', provider: ProviderType.zentao, account: 'ztB'),
      ];

      final board = const BuildZenTaoBugBoard()(
        _q(tickets, const FilterState()),
      );

      expect(board.columns.map((c) => c.column), ZenTaoBugColumn.columns);
      expect(board.total, 6);
      expect(
        board.column(ZenTaoBugColumn.newUnconfirmed).tickets.map((t) => t.id),
        ['new'],
      );
      expect(
        board.column(ZenTaoBugColumn.confirmedToFix).tickets.map((t) => t.id),
        ['confirmed'],
      );
      expect(
        board.column(ZenTaoBugColumn.resolvedVerify).tickets.map((t) => t.id),
        ['fixed'],
      );
      expect(board.column(ZenTaoBugColumn.postponed).tickets.map((t) => t.id), [
        'postponed',
      ]);
      expect(board.column(ZenTaoBugColumn.nonFix).tickets.map((t) => t.id), [
        'nonfix',
      ]);
      expect(board.column(ZenTaoBugColumn.closed).tickets.map((t) => t.id), [
        'closed',
      ]);
    });

    test('leaves the Closed column and its bugs off without includeClosed', () {
      final board = const BuildZenTaoBugBoard(includeClosed: false)(
        _q([
          _ztBug(
            id: 'closed',
            providerStatus: 'closed',
            resolution: 'fixed',
            status: UnifiedStatus.done,
          ),
        ], const FilterState()),
      );

      expect(
        board.columns.map((c) => c.column),
        isNot(contains(ZenTaoBugColumn.closed)),
      );
      expect(board.total, 0);
    });

    test('on Related to me every column draws on its one merged view', () {
      for (final c in ZenTaoBugColumn.values) {
        expect(ZenTaoBugStream.of(c, related: true).codes, [
          'assigntome',
          'openedbyme',
          'resolvedbyme',
        ]);
      }
    });

    test('each column draws on the server view that holds its bugs', () {
      expect(
        {for (final c in ZenTaoBugColumn.values) c: ZenTaoBugStream.of(c).code},
        {
          ZenTaoBugColumn.newUnconfirmed: 'unconfirmed',
          ZenTaoBugColumn.confirmedToFix: 'unresolved',
          ZenTaoBugColumn.resolvedVerify: 'toclosed',
          ZenTaoBugColumn.postponed: 'toclosed',
          ZenTaoBugColumn.nonFix: 'toclosed',
          ZenTaoBugColumn.closed: 'all',
        },
      );
    });
  });

  group('BuildZenTaoTaskBoard', () {
    test('groups ZenTao tasks into native task workflow columns', () {
      final tickets = [
        _ztTask(id: 'wait', providerStatus: 'wait'),
        _ztTask(
          id: 'doing',
          providerStatus: 'doing',
          status: UnifiedStatus.inprogress,
        ),
        _ztTask(
          id: 'pause',
          providerStatus: 'pause',
          status: UnifiedStatus.blocked,
        ),
        _ztTask(
          id: 'done',
          providerStatus: 'done',
          status: UnifiedStatus.review,
        ),
        _ztTask(
          id: 'closed',
          providerStatus: 'closed',
          status: UnifiedStatus.done,
        ),
        _ztTask(
          id: 'cancel',
          providerStatus: 'cancel',
          status: UnifiedStatus.done,
        ),
        _ztBug(id: 'not-task', providerStatus: 'active'),
      ];

      final board = const BuildZenTaoTaskBoard()(
        _q(tickets, const FilterState()),
      );

      expect(board.columns.map((c) => c.column), ZenTaoTaskColumn.columns);
      expect(board.total, 6);
      expect(
        board.column(ZenTaoTaskColumn.notStarted).tickets.map((t) => t.id),
        ['wait'],
      );
      expect(
        board.column(ZenTaoTaskColumn.inProgress).tickets.map((t) => t.id),
        ['doing'],
      );
      expect(board.column(ZenTaoTaskColumn.paused).tickets.map((t) => t.id), [
        'pause',
      ]);
      expect(
        board.column(ZenTaoTaskColumn.doneVerify).tickets.map((t) => t.id),
        ['done'],
      );
      expect(board.column(ZenTaoTaskColumn.closed).tickets.map((t) => t.id), [
        'closed',
      ]);
      expect(board.column(ZenTaoTaskColumn.canceled).tickets.map((t) => t.id), [
        'cancel',
      ]);
    });
  });
}
