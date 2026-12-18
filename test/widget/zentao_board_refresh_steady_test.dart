import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/app/di/service_locator.dart';
import 'package:work_nexus/core/database/database.dart';
import 'package:work_nexus/core/di/providers.dart';
import 'package:work_nexus/core/domain/adapters/provider_adapter.dart';
import 'package:work_nexus/core/domain/entities/account.dart';
import 'package:work_nexus/core/domain/entities/ticket.dart';
import 'package:work_nexus/core/domain/repositories/ticket_repository.dart';
import 'package:work_nexus/core/domain/value_objects/priority.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/domain/value_objects/ticket_sort.dart';
import 'package:work_nexus/core/domain/value_objects/unified_status.dart';
import 'package:work_nexus/core/domain/value_objects/zentao_bug_column.dart';
import 'package:work_nexus/core/error/result.dart';
import 'package:work_nexus/core/navigation/navigation_providers.dart';
import 'package:work_nexus/core/settings/app_settings.dart';
import 'package:work_nexus/core/tools/tool_registry_provider.dart';
import 'package:work_nexus/core/util/cancel_signal.dart';
import 'package:work_nexus/core/util/synthetic_labels.dart';
import 'package:work_nexus/tools/zentao/domain/repositories/zentao_view_pages.dart';
import 'package:work_nexus/tools/zentao/domain/usecases/build_zentao_bug_board.dart';
import 'package:work_nexus/tools/zentao/presentation/providers/zentao_board_providers.dart';
import 'package:work_nexus/tools/zentao/presentation/providers/zentao_bug_streams.dart';
import 'package:work_nexus/tools/zentao/presentation/providers/zentao_data_providers.dart';
import 'package:work_nexus/tools/zentao/zentao_module.dart';

import '../support/di_test_harness.dart';

class _Nav extends AppNavController {
  @override
  AppNavState build() => const AppNavState(
    rail: RailTarget.account('zt'),
    locations: {
      'zt': ToolLocation(section: SectionId('zentao.bugs'), scopeId: '1'),
    },
  );
}

const _account = Account(
  id: 'zt',
  workspaceId: 'ws',
  providerType: ProviderType.zentao,
  handle: 'me',
  baseUrl: 'https://zentao.test',
);
const _product = ProviderProduct(id: '1', name: 'A', accountId: 'zt');

/// Bug [id] of product 1: new (unconfirmed), confirmed, or resolved as fixed.
Ticket _bug(int id, {String status = 'new'}) => Ticket(
  id: 'zt:bug:$id',
  accountId: 'zt',
  projectId: 'zt:p',
  providerType: ProviderType.zentao,
  externalKey: '$id',
  externalType: 'Bug',
  title: 'Bug $id',
  body: '',
  priority: Priority.medium,
  status: status == 'new' ? UnifiedStatus.inbox : UnifiedStatus.todo,
  providerStatus: status == 'resolved' ? 'resolved' : 'active',
  sourceHash: '$id-$status',
  labels: [
    zentaoProductLabel('1'),
    if (status == 'resolved') 'resolution:fixed',
  ],
);

/// ZenTao's bug views, whole, each answered after its own delay; a page is
/// written to the database as it arrives, as the real one does.
class _Server implements ZenTaoViewPages {
  _Server(this._tickets);

  final TicketRepository _tickets;
  Map<String, List<Ticket>> views = {};
  final reread = <List<Ticket>>[];

  static const _delays = {'unconfirmed': 5, 'unresolved': 25, 'toclosed': 45};

  @override
  Future<Result<ViewPage>> syncProductBugsPage({
    required String accountId,
    required String productId,
    required String browseType,
    required int page,
    required int limit,
    TicketSort sort = TicketSort.newest,
    CancelSignal? cancel,
  }) async {
    await Future<void>.delayed(
      Duration(milliseconds: _delays[browseType] ?? 0),
    );
    final listed = views[browseType] ?? const <Ticket>[];
    await _tickets.upsertTickets(listed);
    return Ok(ViewPage(tickets: listed, total: listed.length, hasMore: false));
  }

  /// Records what was sent; the rows stay as stored (as for a bug the
  /// server no longer has).
  @override
  Future<Result<void>> rereadTickets(
    List<Ticket> tickets, {
    required String boardLabel,
  }) async {
    reread.add(tickets);
    return const Ok(null);
  }

  @override
  Future<Result<ViewPage>> syncExecutionTasksPage({
    required String accountId,
    required String executionId,
    required String browseType,
    required int page,
    required int limit,
    TicketSort sort = TicketSort.newest,
    CancelSignal? cancel,
  }) => throw UnimplementedError();
}

/// Where the board shows each bug, by its number.
Map<String, ZenTaoBugColumn> _places(ZenTaoBugBoardModel board) => {
  for (final c in board.columns)
    for (final t in c.tickets) t.externalKey: c.column,
};

/// A refresh (or the board opening) must never draw the bugs the database
/// stores for a view that its loaded pages left out: the board moves from
/// what it showed to what ZenTao lists, each card at most once, with no "+"
/// on a column whose count the server gave in full.
void main() {
  late AppDatabase db;
  late _Server server;
  late ProviderContainer container;

  setUp(() async {
    db = await setUpTestLocator(seed: false);
    server = _Server(getIt<TicketRepository>());
    container = ProviderContainer(
      overrides: [
        appNavProvider.overrideWith(_Nav.new),
        lookupsProvider.overrideWithValue((
          accounts: {'zt': _account},
          workspaces: const {},
          projects: const {},
        )),
        initialAppSettingsProvider.overrideWithValue(const AppSettings()),
        toolRegistryProvider.overrideWithValue({
          ProviderType.zentao: const ZentaoModule(),
        }),
        zentaoViewPagesProvider.overrideWithValue(server),
      ],
    );
  });

  tearDown(() async {
    container.dispose();
    await getIt.reset();
    await db.close();
  });

  /// Waits until the board shows [expected].
  Future<void> settle(Map<String, ZenTaoBugColumn> expected) async {
    for (var i = 0; i < 100; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
      if (_places(container.read(zentaoBugBoardProvider)).toString() ==
              expected.toString() &&
          !container.read(zentaoBugSliceProvider).isLoading) {
        return;
      }
    }
    fail(
      'board never showed $expected: '
      '${_places(container.read(zentaoBugBoardProvider))}',
    );
  }

  test(
    'a refresh never shows stored bugs the server no longer lists',
    () async {
      // Bug 7 is stored as new, but ZenTao lists it nowhere (closed there).
      await getIt<TicketRepository>().upsertTickets([
        _bug(1),
        _bug(2, status: 'confirmed'),
        _bug(3, status: 'resolved'),
        _bug(7),
      ]);
      server.views = {
        'unconfirmed': [_bug(1)],
        'unresolved': [_bug(1), _bug(2, status: 'confirmed')],
        'toclosed': [_bug(3, status: 'resolved')],
      };
      container.listen(zentaoBugBoardProvider, (_, _) {});
      container.listen(zentaoBugSliceProvider, (_, _) {});
      container.read(selectedZenTaoProductProvider.notifier).select(_product);
      const before = {
        '1': ZenTaoBugColumn.newUnconfirmed,
        '2': ZenTaoBugColumn.confirmedToFix,
        '3': ZenTaoBugColumn.resolvedVerify,
      };
      await settle(before);
      // Opening read bug 7 again: its stored row is out of date.
      expect(server.reread.single.map((t) => t.externalKey), ['7']);

      // Since: bug 2 was resolved, bug 6 is new.
      server.views = {
        'unconfirmed': [_bug(6), _bug(1)],
        'unresolved': [_bug(6), _bug(1)],
        'toclosed': [_bug(3, status: 'resolved'), _bug(2, status: 'resolved')],
      };
      final shown = <Map<String, ZenTaoBugColumn>>[];
      container.listen(
        zentaoBugBoardProvider,
        (_, board) => shown.add(_places(board)),
      );
      var plus = false;
      container.listen(zentaoBugStreamsProvider, (_, views) {
        if (views.values.any((v) => v.showsMore)) plus = true;
      });

      await container.read(zentaoBugStreamsProvider.notifier).refresh();
      const after = {
        '6': ZenTaoBugColumn.newUnconfirmed,
        '1': ZenTaoBugColumn.newUnconfirmed,
        '3': ZenTaoBugColumn.resolvedVerify,
        '2': ZenTaoBugColumn.resolvedVerify,
      };
      await settle(after);

      expect(shown, isNotEmpty);
      for (final board in shown) {
        expect(board.keys, everyElement(isIn({...before.keys, ...after.keys})));
      }
      // Each bug changes place at most once: no column falls back to what the
      // database stores and then back to the server's.
      for (final bug in {...before.keys, ...after.keys}) {
        final places = [before[bug], for (final b in shown) b[bug]];
        var moves = 0;
        for (var i = 1; i < places.length; i++) {
          if (places[i] != places[i - 1]) moves++;
        }
        expect(moves, lessThanOrEqualTo(1), reason: 'bug $bug: $places');
      }
      expect(plus, isFalse);
    },
  );
}
