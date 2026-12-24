import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/database/database.dart';
import 'package:work_nexus/core/domain/adapters/provider_adapter.dart';
import 'package:work_nexus/core/domain/entities/account.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/navigation/navigation_providers.dart';
import 'package:work_nexus/core/settings/app_settings.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/l10n/app_localizations.dart';
import 'package:work_nexus/shared/shell_pane/sidebar_primitives.dart';
import 'package:work_nexus/tools/zentao/domain/usecases/build_zentao_module_tree.dart';
import 'package:work_nexus/tools/zentao/presentation/nav/zentao_bug_module_pane.dart';
import 'package:work_nexus/tools/zentao/presentation/nav/zentao_pane_rows.dart';
import 'package:work_nexus/tools/zentao/presentation/nav/zentao_task_module_pane.dart';
import 'package:work_nexus/tools/zentao/presentation/providers/zentao_board_providers.dart';
import 'package:work_nexus/tools/zentao/presentation/providers/zentao_module_tree_provider.dart';

import '../support/di_test_harness.dart';

const _account = Account(
  id: 'acc-zt',
  workspaceId: 'ws-1',
  providerType: ProviderType.zentao,
  handle: 'dev_zt',
  baseUrl: 'https://zentao.example.test',
);

const _products = [
  ProviderProduct(id: '1', name: 'Alpha app', accountId: 'acc-zt'),
  ProviderProduct(id: '2', name: 'Beta portal', accountId: 'acc-zt'),
  ProviderProduct(id: '3', name: 'Gamma admin', accountId: 'acc-zt'),
];

ProviderExecution _execution(String id, String name) =>
    ProviderExecution(id: id, name: name, projectId: '9', accountId: 'acc-zt');

/// A pane that follows the open product or execution, as the page does.
class _Pane extends ConsumerWidget {
  const _Pane({required this.bugs});

  final bool bugs;

  @override
  Widget build(BuildContext context, WidgetRef ref) => bugs
      ? ZentaoBugModulePane(
          account: _account,
          location: ToolLocation(
            section: const SectionId('zentao.bugs'),
            scopeId: ref.watch(selectedZenTaoProductProvider)?.productId,
          ),
        )
      : const ZentaoTaskModulePane(account: _account);
}

void main() {
  late AppDatabase db;

  setUp(() async => db = await setUpTestLocator(seed: false));
  tearDown(() async => resetTestLocator(db));

  Future<ProviderContainer> pump(
    WidgetTester tester, {
    required bool bugs,
    AppSettings settings = const AppSettings(),
  }) async {
    final container = ProviderContainer(
      overrides: [
        initialAppSettingsProvider.overrideWithValue(settings),
        zentaoProductsProvider(
          'acc-zt',
        ).overrideWith((ref) => Stream.value(_products)),
        zentaoModuleTreeProvider(
          bugs,
        ).overrideWithValue(const AsyncData(ZenTaoModuleTree.empty)),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppL10n.localizationsDelegates,
          supportedLocales: AppL10n.supportedLocales,
          theme: buildAppTheme(
            variant: AppThemeVariant.light,
            surface: SurfaceStyle.outline,
            density: AppDensity.comfortable,
          ),
          home: Scaffold(
            body: SizedBox(width: 300, height: 800, child: _Pane(bugs: bugs)),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  Future<void> openProducts(
    WidgetTester tester,
    ProviderContainer c,
    List<int> order,
  ) async {
    for (final i in order) {
      c.read(selectedZenTaoProductProvider.notifier).select(_products[i]);
      await tester.pumpAndSettle();
    }
  }

  double top(WidgetTester tester, String text) =>
      tester.getTopLeft(find.text(text)).dy;

  /// Whether [name] is listed under the Recent heading.
  bool inRecent(WidgetTester tester, String name) =>
      find.text('Recent').evaluate().isNotEmpty &&
      find.text(name).evaluate().isNotEmpty &&
      top(tester, name) > top(tester, 'Recent');

  Future<void> pin(WidgetTester tester, String name) async {
    await tester.tap(
      find.descendant(
        of: find.ancestor(
          of: find.text(name),
          matching: find.byType(ZenTaoPaneRow),
        ),
        matching: find.byType(SidebarPinButton),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('Bugs', () {
    testWidgets('Recent is hidden while nothing was opened before', (
      tester,
    ) async {
      final c = await pump(tester, bugs: true);
      expect(find.text('Recent'), findsNothing);
      await openProducts(tester, c, [0]);
      // The one open shows above, so Recent has nothing yet.
      expect(find.text('Recent'), findsNothing);
      await disposeTree(tester);
    });

    testWidgets('the product just left heads Recent; the open one stays out', (
      tester,
    ) async {
      final c = await pump(tester, bugs: true);
      await openProducts(tester, c, [0, 1, 2]);
      expect(inRecent(tester, 'Gamma admin'), isFalse);
      expect(inRecent(tester, 'Beta portal'), isTrue);
      expect(inRecent(tester, 'Alpha app'), isTrue);
      expect(top(tester, 'Beta portal'), lessThan(top(tester, 'Alpha app')));
      await disposeTree(tester);
    });

    testWidgets('pinning a recent product moves it up into the list above', (
      tester,
    ) async {
      final c = await pump(tester, bugs: true);
      await openProducts(tester, c, [0, 1, 2]);
      await pin(tester, 'Alpha app');
      expect(find.text('Alpha app'), findsOneWidget);
      expect(inRecent(tester, 'Alpha app'), isFalse);
      expect(
        top(tester, 'Alpha app'),
        lessThan(top(tester, 'Other products…')),
      );
      expect(inRecent(tester, 'Beta portal'), isTrue);
      await disposeTree(tester);
    });

    testWidgets('a click on a recent product opens it', (tester) async {
      final c = await pump(tester, bugs: true);
      await openProducts(tester, c, [0, 1]);
      await tester.tap(find.text('Alpha app'));
      await tester.pumpAndSettle();
      expect(c.read(selectedZenTaoProductProvider)?.productId, '1');
      expect(inRecent(tester, 'Beta portal'), isTrue);
      expect(inRecent(tester, 'Alpha app'), isFalse);
      await disposeTree(tester);
    });

    testWidgets('Recent is kept across a restart', (tester) async {
      var c = await pump(tester, bugs: true);
      await openProducts(tester, c, [0, 1]);
      final kept = c.read(appSettingsProvider);
      await disposeTree(tester);

      c = await pump(tester, bugs: true, settings: kept);
      await openProducts(tester, c, [2]);
      expect(inRecent(tester, 'Beta portal'), isTrue);
      expect(inRecent(tester, 'Alpha app'), isTrue);
      await disposeTree(tester);
    });
  });

  group('Tasks', () {
    testWidgets('the execution just left heads Recent; pinned ones move up', (
      tester,
    ) async {
      final c = await pump(tester, bugs: false);
      expect(find.text('Recent'), findsNothing);
      final notifier = c.read(selectedZenTaoExecutionProvider.notifier);
      for (final (id, name) in [
        ('11', 'Sprint 11'),
        ('12', 'Sprint 12'),
        ('13', 'Sprint 13'),
      ]) {
        notifier.select(_execution(id, name));
        await tester.pumpAndSettle();
      }
      expect(inRecent(tester, 'Sprint 13'), isFalse);
      expect(inRecent(tester, 'Sprint 12'), isTrue);
      expect(top(tester, 'Sprint 12'), lessThan(top(tester, 'Sprint 11')));

      await pin(tester, 'Sprint 11');
      expect(inRecent(tester, 'Sprint 11'), isFalse);
      expect(
        top(tester, 'Sprint 11'),
        lessThan(top(tester, 'Other executions…')),
      );

      await tester.tap(find.text('Sprint 12'));
      await tester.pumpAndSettle();
      expect(c.read(selectedZenTaoExecutionProvider)?.executionId, '12');
      expect(inRecent(tester, 'Sprint 13'), isTrue);
      await disposeTree(tester);
    });
  });
}
