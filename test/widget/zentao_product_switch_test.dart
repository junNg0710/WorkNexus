import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:work_nexus/app/di/service_locator.dart';
import 'package:work_nexus/core/di/providers.dart';
import 'package:work_nexus/core/domain/adapters/provider_adapter.dart';
import 'package:work_nexus/core/domain/entities/account.dart';
import 'package:work_nexus/core/domain/entities/ticket.dart';
import 'package:work_nexus/core/domain/value_objects/priority.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/domain/value_objects/unified_status.dart';
import 'package:work_nexus/core/error/result.dart';
import 'package:work_nexus/core/navigation/navigation_providers.dart';
import 'package:work_nexus/core/settings/app_settings.dart';
import 'package:work_nexus/core/tools/tool_registry_provider.dart';
import 'package:work_nexus/core/util/cancel_signal.dart';
import 'package:work_nexus/core/util/synthetic_labels.dart';
import 'package:work_nexus/tools/zentao/domain/repositories/zentao_view_pages.dart';
import 'package:work_nexus/tools/zentao/presentation/providers/zentao_board_providers.dart';
import 'package:work_nexus/tools/zentao/zentao_module.dart';

class _MockViewPages extends Mock implements ZenTaoViewPages {}

class _Nav extends AppNavController {
  _Nav(this.section);
  final String section;

  @override
  AppNavState build() => AppNavState(
    rail: const RailTarget.account('zt'),
    locations: {'zt': ToolLocation(section: SectionId(section), scopeId: '1')},
  );
}

const _account = Account(
  id: 'zt',
  workspaceId: 'ws',
  providerType: ProviderType.zentao,
  handle: 'me',
  baseUrl: 'https://zentao.test',
);
const _a = ProviderProduct(id: '1', name: 'A', accountId: 'zt');
const _b = ProviderProduct(id: '2', name: 'B', accountId: 'zt');
const _e1 = ProviderExecution(
  id: '1',
  name: 'E1',
  projectId: 'p',
  accountId: 'zt',
);
const _e2 = ProviderExecution(
  id: '2',
  name: 'E2',
  projectId: 'p',
  accountId: 'zt',
);

Ticket _bug(int id, String product) => Ticket(
  id: 'zt:bug:$id',
  accountId: 'zt',
  projectId: 'zt:p',
  providerType: ProviderType.zentao,
  externalKey: '$id',
  externalType: 'Bug',
  title: 'Bug $id',
  body: '',
  priority: Priority.medium,
  status: UnifiedStatus.todo,
  providerStatus: 'active',
  sourceHash: 'h',
  labels: [zentaoProductLabel(product)],
);

Ticket _task(int id, String execution) => _bug(id, '0').copyWith(
  id: 'zt:task:$id',
  externalType: 'Task',
  providerStatus: 'wait',
  labels: [zentaoExecutionLabel(execution)],
);

ProviderContainer _open(String section, List<Ticket> cached) {
  final container = ProviderContainer(
    overrides: [
      appNavProvider.overrideWith(() => _Nav(section)),
      ticketsProvider.overrideWith((ref) => Stream.value(cached)),
      lookupsProvider.overrideWithValue((
        accounts: {'zt': _account},
        workspaces: const {},
        projects: const {},
      )),
      initialAppSettingsProvider.overrideWithValue(const AppSettings()),
      toolRegistryProvider.overrideWithValue({
        ProviderType.zentao: const ZentaoModule(),
      }),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

/// Switching products (or executions) draws the new board's tickets from the
/// database at once and keeps them while its first pages load; a page
/// changes them in place, dropping only what it shows is gone.
void main() {
  late _MockViewPages pages;
  final cached = [
    _bug(1, '1'),
    _bug(2, '1'),
    _bug(9, '2'), // gone from the server: newer than what its page holds
    _bug(8, '2'),
    _bug(7, '2'), // older: on a page still to come
  ];
  late Completer<Result<ViewPage>> firstPage;

  setUpAll(() {
    registerFallbackValue(CancelSignal());
    registerFallbackValue(<Ticket>[]);
  });

  setUp(() async {
    pages = _MockViewPages();
    firstPage = Completer();
    await getIt.reset();
    getIt.registerSingleton<ZenTaoViewPages>(pages);
    when(
      () => pages.rereadTickets(any(), boardLabel: any(named: 'boardLabel')),
    ).thenAnswer((_) async => const Ok(null));
    // Product A's pages never come: it shows what the database holds.
    when(
      () => pages.syncProductBugsPage(
        accountId: any(named: 'accountId'),
        productId: '1',
        browseType: any(named: 'browseType'),
        page: any(named: 'page'),
        limit: any(named: 'limit'),
        cancel: any(named: 'cancel'),
      ),
    ).thenAnswer((_) => Completer<Result<ViewPage>>().future);
    when(
      () => pages.syncProductBugsPage(
        accountId: any(named: 'accountId'),
        productId: '2',
        browseType: any(named: 'browseType'),
        page: any(named: 'page'),
        limit: any(named: 'limit'),
        cancel: any(named: 'cancel'),
      ),
    ).thenAnswer((_) => firstPage.future);
    when(
      () => pages.syncExecutionTasksPage(
        accountId: any(named: 'accountId'),
        executionId: '1',
        browseType: any(named: 'browseType'),
        page: any(named: 'page'),
        limit: any(named: 'limit'),
        cancel: any(named: 'cancel'),
      ),
    ).thenAnswer((_) => Completer<Result<ViewPage>>().future);
    when(
      () => pages.syncExecutionTasksPage(
        accountId: any(named: 'accountId'),
        executionId: '2',
        browseType: any(named: 'browseType'),
        page: any(named: 'page'),
        limit: any(named: 'limit'),
        cancel: any(named: 'cancel'),
      ),
    ).thenAnswer((_) => firstPage.future);
  });

  tearDown(getIt.reset);

  test('the board never empties while the new product loads', () async {
    final container = _open('zentao.bugs', cached);
    container.read(selectedZenTaoProductProvider.notifier).select(_a);
    final shown = <Set<String>>[];
    container.listen(zentaoBugBoardProvider, (_, board) {
      shown.add({
        for (final c in board.columns)
          for (final t in c.tickets) t.externalKey,
      });
    }, fireImmediately: true);
    await pumpEventQueue();
    expect(shown.last, {'1', '2'});

    // As the side pane does: the page and the selection move together.
    shown.clear();
    container.read(appNavProvider.notifier).selectScope(_b.id);
    container.read(selectedZenTaoProductProvider.notifier).select(_b);
    await pumpEventQueue();

    expect(shown, isNotEmpty);
    expect(shown, everyElement(isNotEmpty));
    expect(shown.last, {'9', '8', '7'});

    // The first page comes with bug 8 and more to load.
    firstPage.complete(
      Ok(ViewPage(tickets: [_bug(8, '2')], total: 30, hasMore: true)),
    );
    await pumpEventQueue();

    expect(shown, everyElement(isNotEmpty));
    expect(shown.last, {'8', '7'});
    // Bug 9 is stored as open, but the page passed it over: its row is read
    // again, so the database says what ZenTao lists.
    final reread = verify(
      () => pages.rereadTickets(
        captureAny(),
        boardLabel: captureAny(named: 'boardLabel'),
      ),
    ).captured;
    expect(reread, [
      [cached[2]],
      zentaoProductLabel('2'),
    ]);
  });

  test('the task board never empties while the new execution loads', () async {
    final container = _open('zentao.tasks', [
      _task(1, '1'),
      _task(9, '2'),
      _task(8, '2'),
      _task(7, '2'),
    ]);
    container.read(selectedZenTaoExecutionProvider.notifier).select(_e1);
    final shown = <Set<String>>[];
    container.listen(zentaoTaskBoardProvider, (_, board) {
      shown.add({
        for (final c in board.columns)
          for (final t in c.tickets) t.externalKey,
      });
    }, fireImmediately: true);
    await pumpEventQueue();
    expect(shown.last, {'1'});

    // As openExecutionBoard does: the page and the selection move together.
    shown.clear();
    container.read(appNavProvider.notifier).selectScope(_e2.id);
    container.read(selectedZenTaoExecutionProvider.notifier).select(_e2);
    await pumpEventQueue();

    expect(shown, isNotEmpty);
    expect(shown, everyElement(isNotEmpty));
    expect(shown.last, {'9', '8', '7'});

    firstPage.complete(
      Ok(ViewPage(tickets: [_task(8, '2')], total: 30, hasMore: true)),
    );
    await pumpEventQueue();

    expect(shown, everyElement(isNotEmpty));
    expect(shown.last, {'8', '7'});
  });
}
