import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
import 'package:work_nexus/shared/detail/presentation/widgets/detail_top_bar.dart';

class _MockDetailService extends Mock implements TicketDetailService {}

/// A detail of the shared top bar over a comment field.
class _FakeModule extends ToolModule {
  const _FakeModule();

  @override
  ProviderType get providerType => ProviderType.github;

  @override
  Widget? buildDetail(
    BuildContext context,
    Ticket ticket, {
    VoidCallback? onClose,
  }) => Column(
    children: [
      DetailTopBar(
        ticket: ticket,
        place: const SizedBox.shrink(),
        onClose: onClose ?? () {},
      ),
      Text('detail of ${ticket.id}'),
      const TextField(),
    ],
  );

  @override
  Widget? buildActions(BuildContext context, Ticket ticket) => null;
}

Ticket _ticket(String id) => Ticket(
  id: id,
  accountId: 'acc',
  projectId: 'p',
  providerType: ProviderType.github,
  externalKey: id,
  title: id,
  body: '',
  priority: Priority.medium,
  status: UnifiedStatus.todo,
  providerStatus: 'open',
  sourceHash: 'h',
);

void main() {
  const ids = ['t1', 't2', 't3'];

  setUpAll(() => registerFallbackValue(_ticket('t1')));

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
            ProviderType.github: _FakeModule(),
          }),
          ticketsProvider.overrideWith(
            (ref) => Stream.value([for (final id in ids) _ticket(id)]),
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

  testWidgets('J and K walk the list, but not while typing', (tester) async {
    final nav = await pump(tester);
    nav.openTicket('t1', among: ids);
    await tester.pumpAndSettle();
    expect(find.text('1/3'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.keyJ);
    await tester.pumpAndSettle();
    expect(find.text('detail of t2'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
    await tester.pumpAndSettle();
    expect(find.text('detail of t1'), findsOneWidget);

    await tester.tap(find.byType(TextField));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyJ);
    await tester.pumpAndSettle();
    expect(find.text('detail of t1'), findsOneWidget);
  });

  testWidgets('a half-written comment stays off the next ticket', (
    tester,
  ) async {
    final nav = await pump(tester);
    nav.openTicket('t1', among: ids);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'for t1 only');

    await tester.tap(find.byTooltip('Next ticket (J)'));
    await tester.pumpAndSettle();
    expect(find.text('detail of t2'), findsOneWidget);
    expect(find.text('for t1 only'), findsNothing);
  });

  testWidgets('a ticket from elsewhere offers no stepping', (tester) async {
    final nav = await pump(tester);
    nav.openTicket('t1');
    await tester.pumpAndSettle();
    expect(find.text('detail of t1'), findsOneWidget);
    expect(find.byTooltip('Next ticket (J)'), findsNothing);
  });

  testWidgets('pinning moves the list aside, until closed or unpinned', (
    tester,
  ) async {
    final nav = await pump(tester);
    nav.openTicket('t1', among: ids);
    await tester.pumpAndSettle();
    expect(listWidth(tester), 1440);

    await tester.tap(find.byTooltip('Pin beside the list'));
    await tester.pumpAndSettle();
    final beside = listWidth(tester);
    expect(beside, lessThan(1000));
    expect(
      tester.getTopLeft(find.byType(DetailTopBar)).dx,
      greaterThanOrEqualTo(beside),
    );

    // The list is in use: a click on it does not close the detail.
    await tester.tapAt(const Offset(200, 400));
    await tester.pumpAndSettle();
    expect(find.text('detail of t1'), findsOneWidget);

    nav.closeTicket();
    await tester.pumpAndSettle();
    expect(listWidth(tester), 1440);

    nav.openTicket('t2', among: ids);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Unpin'));
    await tester.pumpAndSettle();
    expect(listWidth(tester), 1440);
  });

  testWidgets('a small window slides the detail over, with no pin', (
    tester,
  ) async {
    final nav = await pump(tester, width: 1000);
    nav.openTicket('t1', among: ids);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Pin beside the list'), findsNothing);
    expect(listWidth(tester), 1000);
  });

  testWidgets('a pinned ticket that is gone can still be closed', (
    tester,
  ) async {
    final nav = await pump(tester);
    nav.openTicket('t1', among: ids);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Pin beside the list'));
    nav.openTicket('gone');
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(listWidth(tester), 1440);
  });
}
