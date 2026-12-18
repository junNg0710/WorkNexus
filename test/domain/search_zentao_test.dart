import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/domain/adapters/provider_adapter.dart';
import 'package:work_nexus/core/domain/entities/provider_entity.dart';
import 'package:work_nexus/core/domain/entities/ticket.dart';
import 'package:work_nexus/core/domain/value_objects/priority.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/domain/value_objects/unified_status.dart';
import 'package:work_nexus/tools/zentao/domain/entities/zentao_doc_summary.dart';
import 'package:work_nexus/tools/zentao/domain/entities/zentao_person.dart';
import 'package:work_nexus/tools/zentao/domain/entities/zentao_search_hit.dart';
import 'package:work_nexus/tools/zentao/domain/usecases/build_zentao_search_index.dart';
import 'package:work_nexus/tools/zentao/domain/usecases/search_zentao.dart';
import 'package:work_nexus/tools/zentao/domain/value_objects/zentao_search_index.dart';
import 'package:work_nexus/tools/zentao/domain/value_objects/zentao_search_kind.dart';

const _account = (id: 'a1', label: 'thanh');

Ticket _ticket(
  String key,
  String title, {
  String type = 'bug',
  String accountId = 'a1',
  ProviderType provider = ProviderType.zentao,
  DateTime? updatedAt,
  TicketProviderEntity? entity,
}) => Ticket(
  id: '$accountId:$type:$key',
  accountId: accountId,
  projectId: 'p',
  providerType: provider,
  externalKey: key,
  externalType: type,
  title: title,
  body: '',
  priority: Priority.medium,
  status: UnifiedStatus.todo,
  providerStatus: 'active',
  sourceHash: 'h',
  updatedAt: updatedAt,
  providerEntity: entity,
);

ZenTaoSearchIndex _index({
  List<ZenTaoSearchAccount> accounts = const [_account],
  List<Ticket> tickets = const [],
  List<ZenTaoDocHit> docs = const [],
  List<ProviderProduct> products = const [],
  List<ProviderProject> projects = const [],
  List<ZenTaoPerson> people = const [],
}) => const BuildZenTaoSearchIndex()(
  accounts: accounts,
  tickets: tickets,
  people: people,
  docs: docs,
  products: products,
  projects: projects,
);

/// The titles / names of [hits], in order, for compact expectations.
List<String> _labels(List<ZenTaoSearchHit> hits) => [
  for (final hit in hits)
    switch (hit) {
      ZenTaoTicketHit(:final ticket) => 'ticket ${ticket.title}',
      ZenTaoByIdHit(:final type, :final id) => 'lookup $type $id',
      ZenTaoPersonHit(:final person) => 'person ${person.name}',
      ZenTaoDocHit(:final doc) => 'doc ${doc.title}',
      ZenTaoExecutionHit(:final execution) => 'execution ${execution.name}',
      ZenTaoProductHit(:final product) => 'product ${product.name}',
      ZenTaoProjectHit(:final project) => 'project ${project.name}',
      ZenTaoMessageHit(:final message) => 'message ${message.text}',
    },
];

void main() {
  const search = SearchZenTao();

  /// What the All tab shows for [query].
  List<ZenTaoSearchHit> all(ZenTaoSearchIndex index, String query) =>
      search.shown(search(index, query), null);

  test('an empty query finds nothing', () {
    final index = _index(tickets: [_ticket('1', 'Login fails')]);
    expect(all(index, '   '), isEmpty);
    expect(all(index, '#'), isEmpty);
  });

  test('ignores case and Vietnamese diacritics', () {
    final index = _index(tickets: [_ticket('1', 'Lỗi đăng nhập trên iOS')]);
    expect(_labels(all(index, 'LOI DANG')), ['ticket Lỗi đăng nhập trên iOS']);
  });

  test('ranks the number, then title start, word start, inside', () {
    final index = _index(
      tickets: [
        _ticket('7', 'Report has no total'),
        _ticket('9', 'Export report'),
        _ticket('11', 'Reporting page'),
        _ticket('12', 'Misreported totals'),
      ],
    );
    expect(_labels(all(index, 'report')), [
      'ticket Report has no total',
      'ticket Reporting page',
      'ticket Export report',
      'ticket Misreported totals',
    ]);
  });

  test('several words match in any order', () {
    final index = _index(tickets: [_ticket('1', 'Crash when saving a draft')]);
    expect(_labels(all(index, 'draft crash')), [
      'ticket Crash when saving a draft',
    ]);
    expect(all(index, 'draft login'), isEmpty);
  });

  test('equal matches show the most recently changed first', () {
    final index = _index(
      tickets: [
        _ticket('1', 'Sync old', updatedAt: DateTime(2026, 2)),
        _ticket('2', 'Sync new', updatedAt: DateTime(2026, 6)),
      ],
    );
    expect(_labels(all(index, 'sync')), ['ticket Sync new', 'ticket Sync old']);
  });

  test('a number finds the synced ticket and offers the other types', () {
    final index = _index(tickets: [_ticket('1234', 'Synced bug')]);
    expect(_labels(all(index, '#1234')), [
      'ticket Synced bug',
      'lookup task 1234',
      'lookup story 1234',
    ]);
  });

  test('look-up rows name the account only when there are several', () {
    final one = all(_index(), '42').whereType<ZenTaoByIdHit>();
    expect(one.map((h) => h.accountLabel), everyElement(isNull));

    final two = all(
      _index(accounts: const [_account, (id: 'a2', label: 'work')]),
      '42',
    ).whereType<ZenTaoByIdHit>();
    expect(two.length, 6);
    expect(two.last.accountLabel, 'work');
  });

  test('only ZenTao tickets of the searched accounts', () {
    final index = _index(
      tickets: [
        _ticket('1', 'Deploy ours'),
        _ticket('2', 'Deploy other account', accountId: 'a9'),
        _ticket('3', 'Deploy on GitLab', provider: ProviderType.gitlab),
      ],
    );
    expect(_labels(all(index, 'deploy')), ['ticket Deploy ours']);
  });

  test('caps each group', () {
    final index = _index(
      tickets: [for (var i = 0; i < 20; i++) _ticket('$i', 'Item $i')],
    );
    expect(all(index, 'item'), hasLength(8));
  });

  test('groups follow tickets: docs, executions, products, projects', () {
    final index = _index(
      tickets: [
        _ticket(
          '5',
          'Plan the alpha',
          type: 'task',
          entity: const TicketProviderEntity.zentaoTask(
            execution: '30',
            executionName: 'Alpha sprint',
            project: '3',
          ),
        ),
      ],
      docs: const [
        ZenTaoDocHit(
          accountId: 'a1',
          doc: ZenTaoDocSummary(id: 'd1', title: 'Alpha spec', libId: 'l1'),
        ),
      ],
      products: const [
        ProviderProduct(id: 'pr1', name: 'Alpha app', accountId: 'a1'),
      ],
      projects: const [
        ProviderProject(id: '3', name: 'Alpha project', accountId: 'a1'),
      ],
    );
    expect(_labels(all(index, 'alpha')), [
      'ticket Plan the alpha',
      'doc Alpha spec',
      'execution Alpha sprint',
      'product Alpha app',
      'project Alpha project',
    ]);
    final execution = all(index, 'sprint').single as ZenTaoExecutionHit;
    expect(execution.execution.projectId, '3');
    expect(execution.projectName, 'Alpha project');
  });

  test('an execution is listed once, and ZenTao "0" is no execution', () {
    const entity = TicketProviderEntity.zentaoBug(
      execution: '30',
      executionName: 'Beta sprint',
      projectName: 'Beta',
    );
    final index = _index(
      tickets: [
        _ticket('1', 'One', entity: entity),
        _ticket('2', 'Two', entity: entity),
        _ticket(
          '3',
          'Three',
          type: 'task',
          entity: const TicketProviderEntity.zentaoTask(
            execution: '0',
            executionName: 'Beta none',
          ),
        ),
      ],
    );
    final hits = all(index, 'beta').whereType<ZenTaoExecutionHit>();
    expect(hits.map((h) => h.execution.name), ['Beta sprint']);
    expect(hits.single.projectName, 'Beta');
  });

  group('tabs', () {
    final index = _index(
      tickets: [for (var i = 0; i < 20; i++) _ticket('$i', 'Item $i')],
      docs: [
        for (var i = 0; i < 9; i++)
          ZenTaoDocHit(
            accountId: 'a1',
            doc: ZenTaoDocSummary(id: 'd$i', title: 'Item doc $i', libId: 'l'),
          ),
      ],
    );

    test("a kind's tab shows only that kind, and more of it", () {
      final results = search(index, 'item');
      final docs = search.shown(results, ZenTaoSearchKind.docs);
      expect(docs, hasLength(9));
      expect(docs, everyElement(isA<ZenTaoDocHit>()));
      expect(
        search.shown(results, null).whereType<ZenTaoDocHit>(),
        hasLength(5),
      );
    });

    test('counts every match of a kind, and only kinds that matched', () {
      final results = search(index, 'item');
      expect(results.of(ZenTaoSearchKind.tickets), hasLength(20));
      expect(results.has(ZenTaoSearchKind.docs), isTrue);
      expect(results.has(ZenTaoSearchKind.products), isFalse);
    });

    test("a kind's tab is capped too", () {
      const small = SearchZenTao(tabLimit: 12);
      final tickets = small.shown(
        small(index, 'item'),
        ZenTaoSearchKind.tickets,
      );
      expect(tickets, hasLength(12));
    });

    test('look-ups show on the tickets tab, not on others', () {
      final results = search(_index(), '42');
      expect(results.has(ZenTaoSearchKind.tickets), isTrue);
      expect(
        search.shown(results, ZenTaoSearchKind.tickets),
        everyElement(isA<ZenTaoByIdHit>()),
      );
      expect(search.shown(results, ZenTaoSearchKind.docs), isEmpty);
    });
  });
  group('people', () {
    ZenTaoPerson person(String login, String name, {String accountId = 'a1'}) =>
        ZenTaoPerson(
          accountId: accountId,
          userId: login.length,
          login: login,
          name: name,
        );

    final index = _index(
      people: [
        person('thanhnv', 'Nguyễn Văn Thành'),
        person('lan', 'Trần Thị Lan'),
        person('thanh2', 'Thành khác', accountId: 'a9'),
      ],
      tickets: [_ticket('1', 'Ask Thanh about the release')],
    );

    test('by name without diacritics, or by login first', () {
      expect(_labels(all(index, 'thanh')), [
        'ticket Ask Thanh about the release',
        'person Nguyễn Văn Thành',
      ]);
      expect(_labels(all(index, 'lan')), ['person Trần Thị Lan']);
    });

    test('have their own tab, right after the tickets', () {
      final results = search(index, 'thanh');
      expect(results.groups.keys, [
        ZenTaoSearchKind.tickets,
        ZenTaoSearchKind.people,
      ]);
      expect(
        search.shown(results, ZenTaoSearchKind.people),
        everyElement(isA<ZenTaoPersonHit>()),
      );
    });
  });
}
