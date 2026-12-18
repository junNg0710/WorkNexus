import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:work_nexus/app/di/service_locator.dart';
import 'package:work_nexus/core/di/providers.dart';
import 'package:work_nexus/core/domain/adapters/ticket_detail_service.dart';
import 'package:work_nexus/core/domain/entities/account.dart';
import 'package:work_nexus/core/domain/entities/project.dart';
import 'package:work_nexus/core/domain/entities/ticket.dart';
import 'package:work_nexus/core/domain/entities/workspace.dart';
import 'package:work_nexus/core/domain/value_objects/priority.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/domain/value_objects/unified_status.dart';
import 'package:work_nexus/core/error/result.dart';
import 'package:work_nexus/core/navigation/navigation_providers.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/core/tools/tool_module.dart';
import 'package:work_nexus/core/tools/tool_registry_provider.dart';
import 'package:work_nexus/l10n/app_localizations.dart';
import 'package:work_nexus/shared/detail/presentation/detail_overlay.dart';
import 'package:work_nexus/shared/detail/presentation/detail_placement.dart';
import 'package:work_nexus/tools/zentao/presentation/detail/zentao_detail_top_bar.dart';

class _MockDetailService extends Mock implements TicketDetailService {}

/// A ZenTao page of the 2.0 top bar alone.
class _FakeZenTao extends ToolModule {
  const _FakeZenTao();

  @override
  ProviderType get providerType => ProviderType.zentao;

  @override
  Widget? buildDetail(
    BuildContext context,
    Ticket ticket, {
    VoidCallback? onClose,
  }) => Column(
    children: [
      ZenTaoDetailTopBar(ticket: ticket, onClose: onClose),
      Text('page of ${ticket.id}'),
    ],
  );

  @override
  Widget? buildActions(BuildContext context, Ticket ticket) => null;
}

Ticket _bug(String id) => Ticket(
  id: id,
  accountId: 'acc',
  projectId: 'p',
  providerType: ProviderType.zentao,
  externalKey: id.substring(1),
  externalType: 'Bug',
  title: 'Sample bug $id',
  body: '',
  priority: Priority.medium,
  status: UnifiedStatus.todo,
  providerStatus: 'active',
  sourceHash: 'h',
);

void main() {
  const ids = ['b101', 'b102', 'b103'];

  setUpAll(() => registerFallbackValue(_bug('b101')));

  setUp(() async {
    await getIt.reset();
    final service = _MockDetailService();
    when(
      () => service.syncTicketDetail(any()),
    ).thenAnswer((_) async => const Ok(null));
    getIt.registerSingleton<TicketDetailService>(service);
  });
  tearDown(getIt.reset);

  Future<AppNavController> pump(
    WidgetTester tester, {
    double width = 1440,
  }) async {
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          toolRegistryProvider.overrideWithValue(const {
            ProviderType.zentao: _FakeZenTao(),
          }),
          ticketsProvider.overrideWith(
            (ref) => Stream.value([for (final id in ids) _bug(id)]),
          ),
          lookupsProvider.overrideWith(
            (ref) => (
              accounts: const <String, Account>{},
              workspaces: const <String, Workspace>{},
              projects: const <String, Project>{},
            ),
          ),
        ],
        child: MaterialApp(
          localizationsDelegates: AppL10n.localizationsDelegates,
          supportedLocales: AppL10n.supportedLocales,
          theme: buildAppTheme(
            variant: AppThemeVariant.light,
            surface: SurfaceStyle.outline,
            density: AppDensity.comfortable,
          ),
          home: const Scaffold(
            body: Stack(
              children: [
                Row(
                  children: [
                    Expanded(child: SizedBox.expand(key: ValueKey('the list'))),
                    PinnedDetailSpace(),
                  ],
                ),
                DetailOverlay(),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(
      tester.element(find.byType(DetailOverlay)),
    ).read(appNavProvider.notifier);
  }

  double listWidth(WidgetTester tester) =>
      tester.getSize(find.byKey(const ValueKey('the list'))).width;

  testWidgets('a ZenTao page steps through the list it was opened from', (
    tester,
  ) async {
    final nav = await pump(tester);
    nav.openTicket('b102', among: ids);
    await tester.pumpAndSettle();
    expect(find.text('2/3'), findsOneWidget);

    await tester.tap(find.byTooltip('Next ticket (J)'));
    await tester.pumpAndSettle();
    expect(find.text('page of b103'), findsOneWidget);
    expect(find.text('3/3'), findsOneWidget);

    await tester.tap(find.byTooltip('Previous ticket (K)'));
    await tester.pumpAndSettle();
    expect(find.text('page of b102'), findsOneWidget);
  });

  testWidgets('a ZenTao page opened from elsewhere offers no stepping', (
    tester,
  ) async {
    final nav = await pump(tester);
    nav.openTicket('b101');
    await tester.pumpAndSettle();
    expect(find.text('page of b101'), findsOneWidget);
    expect(find.byTooltip('Next ticket (J)'), findsNothing);
  });

  testWidgets('a ZenTao page pins beside the list and unpins', (tester) async {
    final nav = await pump(tester);
    nav.openTicket('b101', among: ids);
    await tester.pumpAndSettle();
    expect(listWidth(tester), 1440);

    await tester.tap(find.byTooltip('Pin beside the list'));
    await tester.pumpAndSettle();
    final beside = listWidth(tester);
    expect(beside, lessThan(1000));
    expect(
      tester.getTopLeft(find.byType(ZenTaoDetailTopBar)).dx,
      greaterThanOrEqualTo(beside),
    );

    await tester.tap(find.byTooltip('Unpin'));
    await tester.pumpAndSettle();
    expect(listWidth(tester), 1440);
  });

  testWidgets('the bar fits a ZenTao page pinned at its narrowest', (
    tester,
  ) async {
    // The smallest window that can pin: the page gets its least width.
    final nav = await pump(tester, width: 1336);
    nav.openTicket('b102', among: ids);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Pin beside the list'));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(ZenTaoDetailTopBar)).width, 480);
    expect(find.text('2/3'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a small window offers no pin on a ZenTao page', (tester) async {
    final nav = await pump(tester, width: 1000);
    nav.openTicket('b101', among: ids);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Pin beside the list'), findsNothing);
  });
}
