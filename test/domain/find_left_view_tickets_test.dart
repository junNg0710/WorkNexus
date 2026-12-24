import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/domain/entities/ticket.dart';
import 'package:work_nexus/core/domain/value_objects/priority.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/domain/value_objects/unified_status.dart';
import 'package:work_nexus/shared/board/domain/entities/paged_view_state.dart';
import 'package:work_nexus/shared/board/domain/usecases/find_left_view_tickets.dart';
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
  PagedViewScopeQuery<String> query(
    List<Ticket> cached,
    Map<String, PagedViewState> views,
  ) => PagedViewScopeQuery(
    tickets: cached,
    loads: PagedViewLoads.of(views),
    viewOf: (t) => t.providerStatus,
  );

  List<String> left(List<Ticket> cached, Map<String, PagedViewState> views) => [
    for (final t in const FindLeftViewTickets<String>()(query(cached, views)))
      t.id,
  ];

  test('a stored ticket a whole view left out is out of date', () {
    expect(
      left(
        [_t('1', 'wait'), _t('2', 'wait'), _t('3', 'done')],
        {
          'wait': const PagedViewState(page: 1, ids: {'1'}, hasMore: false),
          'done': const PagedViewState(page: 1, ids: {'3'}, hasMore: false),
        },
      ),
      ['2'],
    );
  });

  test('with pages left, only the tickets its pages passed over', () {
    // Newest first: 9 sorts before the last loaded (5), 3 after it.
    expect(
      left(
        [_t('9', 'wait'), _t('5', 'wait'), _t('3', 'wait')],
        {
          'wait': const PagedViewState(page: 1, ids: {'5'}),
        },
      ),
      ['9'],
    );
  });

  test('nothing is out of date for a view that has not loaded', () {
    expect(
      left(
        [_t('1', 'wait'), _t('2', 'done')],
        {
          'wait': const PagedViewState(),
          'done': const PagedViewState(page: 1, ids: {'2'}, hasMore: false),
        },
      ),
      isEmpty,
    );
  });

  test('a ticket a view loaded is never out of date, whatever its stored '
      'status', () {
    expect(
      left(
        [_t('1', 'done')],
        {
          'wait': const PagedViewState(page: 1, ids: {'1'}, hasMore: false),
          'done': const PagedViewState(page: 1, hasMore: false),
        },
      ),
      isEmpty,
    );
  });

  test(
    'what the board shows and what is left out split the stored tickets',
    () {
      final cached = [
        _t('9', 'wait'),
        _t('5', 'wait'),
        _t('3', 'wait'),
        _t('2', 'done'),
      ];
      final views = {
        'wait': const PagedViewState(page: 1, ids: {'5'}),
        'done': const PagedViewState(page: 1, hasMore: false),
      };
      final shown = const ScopePagedViewTickets<String>()(query(cached, views));
      final out = const FindLeftViewTickets<String>()(query(cached, views));
      expect({...shown, ...out}, cached.toSet());
      expect(shown.toSet().intersection(out.toSet()), isEmpty);
    },
  );
}
