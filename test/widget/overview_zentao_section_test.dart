import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/app/tool_registry.dart';
import 'package:work_nexus/core/di/providers.dart';
import 'package:work_nexus/core/domain/entities/account.dart';
import 'package:work_nexus/core/domain/entities/ticket.dart';
import 'package:work_nexus/core/domain/entities/workspace.dart';
import 'package:work_nexus/core/domain/value_objects/priority.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/domain/value_objects/unified_status.dart';
import 'package:work_nexus/core/navigation/navigation_providers.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/core/tools/tool_registry_provider.dart';
import 'package:work_nexus/features/workspace_overview/domain/entities/dashboard_activity.dart';
import 'package:work_nexus/features/workspace_overview/domain/entities/dashboard_execution.dart';
import 'package:work_nexus/features/workspace_overview/domain/entities/dashboard_profile.dart';
import 'package:work_nexus/features/workspace_overview/domain/entities/zentao_dashboard.dart';
import 'package:work_nexus/features/workspace_overview/presentation/pages/overview_page.dart';
import 'package:work_nexus/features/workspace_overview/presentation/widgets/assigned_work_list.dart';
import 'package:work_nexus/features/workspace_overview/presentation/widgets/dashboard_card.dart';
import 'package:work_nexus/features/workspace_overview/presentation/widgets/dashboard_work_view.dart';
import 'package:work_nexus/features/workspace_overview/presentation/widgets/tool_strip.dart';
import 'package:work_nexus/features/workspace_overview/presentation/widgets/zentao_overview_section.dart';
import 'package:work_nexus/l10n/app_localizations.dart';

import '../support/dashboard_overrides.dart';

const _workspace = Workspace(
  id: 'ws-1',
  name: 'Mobile App',
  shortCode: 'MA',
  colorValue: 0xFF1D9BF0,
);

Account _account(String id, ProviderType type, {String host = 'example'}) =>
    Account(
      id: id,
      workspaceId: 'ws-1',
      providerType: type,
      handle: 'alice',
      baseUrl: 'https://$host.com',
    );

final _zentao = _account('zt-1', ProviderType.zentao, host: 'zentao');
final _github = _account('gh', ProviderType.github);
final _gitlab = _account('gl', ProviderType.gitlab);

Ticket _ticket(String id, String type, String title) => Ticket(
  id: 'zt-1:${type.toLowerCase()}:$id',
  accountId: 'zt-1',
  projectId: 'zt-1:p',
  providerType: ProviderType.zentao,
  externalKey: id,
  externalType: type,
  title: title,
  body: '',
  priority: Priority.medium,
  status: UnifiedStatus.todo,
  providerStatus: 'wait',
  sourceHash: '',
  assignee: 'alice',
);

ZenTaoDashboard _dashboard(String accountId) => ZenTaoDashboard(
  accountId: accountId,
  profile: const DashboardProfile(account: 'alice', realname: 'Alice Tran'),
  fetchedAt: DateTime.now(),
  executions: [
    for (var i = 1; i <= 6; i++)
      DashboardExecution(
        id: '$i',
        name: 'Sprint $i',
        status: i <= 2 ? 'doing' : 'wait',
        progress: 40,
        end: DateTime.now().add(Duration(days: i)),
      ),
  ],
  executionTotal: 6,
  activities: [
    for (var i = 1; i <= 7; i++)
      DashboardActivity(
        id: '$i',
        actor: 'Bob',
        action: 'resolved',
        objectType: 'bug',
        objectId: '$i',
        objectName: 'Event $i',
      ),
  ],
);

void main() {
  Future<ProviderContainer> pump(
    WidgetTester tester, {
    required List<Account> accounts,
    double width = 1400,
  }) async {
    tester.view.physicalSize = Size(width, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = FakeDashboardRepository({
      for (final a in accounts) a.id: _dashboard(a.id),
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...dashboardOverrides(repository: repository),
          toolRegistryProvider.overrideWithValue(defaultToolRegistry),
          activeWorkspaceProvider.overrideWithValue(_workspace),
          accountsProvider.overrideWith((ref) => Stream.value(accounts)),
          ticketsProvider.overrideWith(
            (ref) => Stream.value([
              _ticket('1', 'Task', 'Wire up push'),
              for (var i = 2; i <= 5; i++) _ticket('$i', 'Bug', 'Bug no $i'),
            ]),
          ),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppL10n.localizationsDelegates,
          supportedLocales: AppL10n.supportedLocales,
          theme: buildAppTheme(
            variant: AppThemeVariant.light,
            surface: SurfaceStyle.outline,
            density: AppDensity.comfortable,
          ),
          home: const Scaffold(body: OverviewPage()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(tester.element(find.byType(OverviewPage)));
  }

  Finder card(String title) =>
      find.ancestor(of: find.text(title), matching: find.byType(DashboardCard));

  testWidgets('the work comes first, then the ZenTao section', (tester) async {
    await pump(tester, accounts: [_zentao, _github]);

    expect(find.byType(ToolChip), findsNWidgets(2));
    final work = tester.getRect(find.byType(AssignedWorkList));
    final section = tester.getRect(find.byType(ZenTaoOverviewSection));
    expect(section.top, greaterThan(work.bottom));
    expect(find.text('ZenTao · alice'), findsOneWidget);
    // Listed once, above: the section does not repeat the open work.
    expect(find.text('Wire up push'), findsOneWidget);
  });

  testWidgets('executions and activity are capped, side by side at one '
      'height; with no Executions tab, no "Show all"', (tester) async {
    await pump(tester, accounts: [_zentao]);

    // Running and ending soonest first: 3 of the 6.
    expect(find.text('Sprint 1'), findsOneWidget);
    expect(find.text('Sprint 2'), findsOneWidget);
    expect(find.text('Sprint 3'), findsOneWidget);
    expect(find.text('Sprint 4'), findsNothing);
    expect(find.text('Event 5'), findsOneWidget);
    expect(find.text('Event 6'), findsNothing);
    expect(
      tester.getSize(card('Executions')).height,
      tester.getSize(card('Recent activity')).height,
    );

    // ZenTao has no Executions tab yet, so there is nothing to show all in.
    expect(
      find.descendant(of: card('Executions'), matching: find.text('Show all')),
      findsNothing,
    );
  });

  testWidgets('without a ZenTao account there is no section', (tester) async {
    await pump(tester, accounts: [_github, _gitlab]);

    expect(find.byType(ZenTaoOverviewSection), findsNothing);
    expect(find.byType(ToolChip), findsNWidgets(2));
    expect(find.byType(AssignedWorkList), findsOneWidget);
  });

  testWidgets('each ZenTao account gets its own section', (tester) async {
    await pump(
      tester,
      accounts: [
        _zentao,
        _account('zt-2', ProviderType.zentao, host: 'other'),
      ],
    );

    expect(find.byType(ZenTaoOverviewSection), findsNWidgets(2));
    expect(find.byType(ToolChip), findsNWidgets(2));
  });

  for (final width in [1400.0, 900.0, 420.0]) {
    testWidgets('no overflow at ${width.round()}px', (tester) async {
      await pump(tester, accounts: [_zentao, _github, _gitlab], width: width);

      expect(tester.takeException(), isNull);
      expect(find.text('Sprint 1'), findsOneWidget);
      if (width < 900) {
        // Narrow: every card stacks.
        expect(
          tester.getTopLeft(card('Recent activity')).dy,
          greaterThan(tester.getBottomLeft(card('Executions')).dy - 1),
        );
      }
    });
  }

  testWidgets('the full list opens in the Overview\'s place and '
      'back returns to it', (tester) async {
    await pump(tester, accounts: [_zentao, _github]);

    await tester.tap(find.text('All tasks and bugs'));
    await tester.pumpAndSettle();
    expect(find.byType(DashboardWorkView), findsOneWidget);
    expect(find.byType(ZenTaoOverviewSection), findsNothing);
    expect(find.text('Bug no 2'), findsWidgets);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.byType(DashboardWorkView), findsNothing);
    expect(find.byType(ZenTaoOverviewSection), findsOneWidget);
  });
}
