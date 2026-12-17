import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/domain/entities/ticket.dart';
import 'package:work_nexus/core/domain/value_objects/priority.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/domain/value_objects/unified_status.dart';
import 'package:work_nexus/core/error/failure.dart';
import 'package:work_nexus/shared/board/domain/entities/paged_view_state.dart';
import 'package:work_nexus/shared/board/domain/usecases/scope_paged_view_tickets.dart';
import 'package:work_nexus/shared/board/domain/value_objects/paged_view_loads.dart';

Ticket _t(String id, String status) => Ticket(
  id: id,
  accountId: 'zt',
  projectId: 'p',
  providerType: ProviderType.zentao,
  externalKey: id,
  title: id,
  body: '',
  priority: Priority.medium,
  status: UnifiedStatus.todo,
  providerStatus: status,
  sourceHash: 'h',
);

void main() {
  const scope = ScopePagedViewTickets<String>();
  final cached = [
    _t('1', 'wait'),
    _t('2', 'wait'), // no longer in the loaded wait view
    _t('3', 'pause'),
    _t('4', 'done'),
  ];

  List<String> ids(Map<String, PagedViewState> views) => [
    for (final t in scope(
      PagedViewScopeQuery(
        tickets: cached,
        loads: PagedViewLoads.of(views),
        viewOf: (t) => t.providerStatus,
      ),
    ))
      t.id,
  ];

  test('a view that loaded every page shows only what it loaded', () {
    expect(
      ids({
        'wait': const PagedViewState(page: 1, ids: {'1'}, hasMore: false),
        'pause': const PagedViewState(page: 1, ids: {'3'}, hasMore: false),
        'done': const PagedViewState(page: 1, ids: {'4'}, hasMore: false),
      }),
      ['1', '3', '4'],
    );
  });

  test('a view with pages left drops only the cached tickets its loaded '
      'pages pass over', () {
    final waiting = [
      _t('7', 'wait'), // newer than what loaded: gone from the view
      _t('5', 'wait'),
      _t('2', 'wait'), // older: may be on a page still to come
    ];
    final shown = scope(
      PagedViewScopeQuery(
        tickets: waiting,
        loads: PagedViewLoads.of({
          'wait': const PagedViewState(page: 1, ids: {'5'}),
        }),
        viewOf: (t) => t.providerStatus,
      ),
    );
    expect([for (final t in shown) t.id], ['5', '2']);
  });

  test('a shared view with pages left keeps the cached tickets of a column '
      'its pages have not reached', () {
    final shared = [
      _t('9', 'resolved'),
      _t('8', 'resolved'), // dropped from the server's view
      _t('6', 'resolved'), // loaded pages land in the database too
      _t('3', 'nonfix'), // further on, past the loaded page
    ];
    final shown = scope(
      PagedViewScopeQuery(
        tickets: shared,
        loads: PagedViewLoads.of({
          'toclosed': const PagedViewState(page: 1, ids: {'9', '6'}),
        }),
        viewOf: (_) => 'toclosed',
      ),
    );
    expect([for (final t in shown) t.id], ['9', '6', '3']);
  });

  test('a switch keeps every cached card while the first page loads', () {
    expect(
      ids({
        'wait': const PagedViewState(loading: true),
        'pause': const PagedViewState(loading: true),
        'done': const PagedViewState(loading: true),
      }),
      ['1', '2', '3', '4'],
    );
  });

  test('a view that failed or has not loaded keeps its cached tickets', () {
    expect(
      ids({
        'wait': const PagedViewState(page: 1, ids: {'1'}, hasMore: false),
        'pause': const PagedViewState(failure: NetworkFailure('offline')),
        'done': const PagedViewState(),
      }),
      ['1', '3', '4'],
    );
  });

  test('a ticket loaded under one view still shows after its status moves', () {
    expect(
      ids({
        'wait': const PagedViewState(page: 1, ids: {'4'}, hasMore: false),
        'pause': const PagedViewState(page: 1, hasMore: false),
        'done': const PagedViewState(page: 1, hasMore: false),
      }),
      ['4'],
    );
  });
}
