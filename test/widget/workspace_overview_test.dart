import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/app/shell/settings_nav_pane.dart';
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
import 'package:work_nexus/features/workspace_overview/domain/entities/assigned_work_item.dart';
import 'package:work_nexus/features/workspace_overview/presentation/pages/integrations_page.dart';
import 'package:work_nexus/features/workspace_overview/presentation/pages/members_page.dart';
import 'package:work_nexus/features/workspace_overview/presentation/pages/overview_page.dart';
import 'package:work_nexus/features/workspace_overview/presentation/providers/overview_providers.dart';
import 'package:work_nexus/features/workspace_overview/presentation/widgets/assigned_work_list.dart';
import 'package:work_nexus/features/workspace_overview/presentation/widgets/assigned_work_row.dart';
import 'package:work_nexus/features/workspace_overview/presentation/widgets/tool_strip.dart';
import 'package:work_nexus/features/workspace_overview/presentation/widgets/zentao_overview_section.dart';
import 'package:work_nexus/l10n/app_localizations.dart';

import '../support/dashboard_overrides.dart';

const _testWorkspace = Workspace(
  id: 'ws-1',
  name: 'Mobile App',
  shortCode: 'MA',
  colorValue: 0xFF1D9BF0,
);

const _accountZentao = Account(
  id: 'acc-zt',
  workspaceId: 'ws-1',
  providerType: ProviderType.zentao,
  handle: 'alice',
  baseUrl: 'https://zentao.example.com',
);

const _accountGithub = Account(
  id: 'acc-gh',
  workspaceId: 'ws-1',
  providerType: ProviderType.github,
  handle: 'octocat',
  baseUrl: 'https://api.github.com',
);

const _accountGitlab = Account(
  id: 'acc-gl',
  workspaceId: 'ws-1',
  providerType: ProviderType.gitlab,
  handle: 'tanuki',
  baseUrl: 'https://gitlab.com',
);

Ticket _makeTicket({
  required String id,
  required String title,
  required ProviderType provider,
  String? assignee,
}) {
  return Ticket(
    id: id,
    accountId: 'acc-zt',
    projectId: 'p-1',
    providerType: provider,
    externalKey: id,
    externalType: 'task',
    title: title,
    body: 'description',
    providerStatus: 'doing',
    sourceHash: 'hash',
    status: UnifiedStatus.inprogress,
    priority: Priority.high,
    assignee: assignee,
    createdAt: DateTime.utc(2026, 10, 2),
    updatedAt: DateTime.utc(2026, 10, 10),
  );
}

/// Noon, [days] from today.
DateTime _day(int days) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day + days, 12);
}

AssignedWorkItem _item(String title, {DateTime? due}) => AssignedWorkItem(
  ticketId: title,
  provider: ProviderType.zentao,
  externalType: 'Task',
  displayKey: 'TASK-1',
  title: title,
  status: UnifiedStatus.todo,
  statusLabel: 'wait',
  reason: AssignedReason.assignee,
  due: due,
);

class _TestNavController extends AppNavController {
  AppNavState get currentState => state;
}

Widget _buildTestApp({
  required Widget child,
  List<Account> accounts = const [],
  List<Ticket> tickets = const [],
  List<AssignedWorkItem>? work,
  Workspace? activeWorkspace = _testWorkspace,
  _TestNavController? navNotifier,
}) {
  return ProviderScope(
    overrides: [
      ...dashboardOverrides(),
      toolRegistryProvider.overrideWithValue(defaultToolRegistry),
      activeWorkspaceProvider.overrideWithValue(activeWorkspace),
      accountsProvider.overrideWith((ref) => Stream.value(accounts)),
      ticketsProvider.overrideWith((ref) => Stream.value(tickets)),
      if (work != null) assignedWorkProvider.overrideWithValue(work),
      if (navNotifier != null) appNavProvider.overrideWith(() => navNotifier),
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
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Workspace Overview', () {
    testWidgets(
      'overview with 0 accounts shows empty state with connect action',
      (tester) async {
        var connectCalled = false;
        await tester.pumpWidget(
          _buildTestApp(
            child: OverviewPage(onConnect: () => connectCalled = true),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('No tools connected yet'), findsOneWidget);
        expect(
          find.text(
            'Connect a tool to start tracking work across your projects.',
          ),
          findsOneWidget,
        );
        final connectBtn = find.text('Connect a tool');
        expect(connectBtn, findsOneWidget);

        await tester.tap(connectBtn);
        await tester.pumpAndSettle();
        expect(connectCalled, isTrue);
      },
    );

    testWidgets('overview leads with the assigned work, its tools a chip '
        'away', (tester) async {
      final navNotifier = _TestNavController();
      await tester.pumpWidget(
        _buildTestApp(
          child: const OverviewPage(),
          accounts: [_accountZentao, _accountGithub, _accountGitlab],
          tickets: [
            _makeTicket(
              id: 'TASK-101',
              title: 'Build auth flow',
              provider: ProviderType.zentao,
              assignee: 'alice',
            ),
          ],
          navNotifier: navNotifier,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Your work'), findsOneWidget);
      expect(find.text('Nothing is pressing right now'), findsOneWidget);
      expect(find.text('Build auth flow'), findsOneWidget);
      expect(find.byType(ToolChip), findsNWidgets(3));
      expect(
        tester.getTopLeft(find.byType(AssignedWorkList)).dy,
        lessThan(tester.getTopLeft(find.byType(ZenTaoOverviewSection)).dy),
      );

      await tester.tap(find.widgetWithText(ToolChip, 'GitLab'));
      await tester.pump();
      expect(navNotifier.currentState.rail, const RailTarget.account('acc-gl'));
    });

    testWidgets('the assigned work is grouped by what presses first, and the '
        'title sums it up', (tester) async {
      await tester.pumpWidget(
        _buildTestApp(
          child: const OverviewPage(),
          accounts: [_accountZentao],
          work: [
            _item('Late', due: _day(-2)),
            _item('Now', due: _day(0)),
            _item('Soon', due: _day(3)),
            const AssignedWorkItem(
              ticketId: 'Review',
              provider: ProviderType.gitlab,
              externalType: 'MergeRequest',
              displayKey: '!842',
              title: 'Review',
              status: UnifiedStatus.review,
              statusLabel: 'opened',
              reason: AssignedReason.reviewer,
              author: 'Dyno',
              additions: 124,
              deletions: 38,
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('1 overdue, 1 due today, 1 waiting for your review'),
        findsOneWidget,
      );
      final tops = [
        for (final text in [
          'Overdue',
          'Late',
          'Today',
          'Now',
          'Waiting for your review',
          'Review',
          'Up next',
          'Soon',
        ])
          tester.getTopLeft(find.text(text)).dy,
      ];
      expect(tops, [...tops]..sort());
      expect(find.text('2 days late'), findsOneWidget);
      expect(find.text('Due today'), findsOneWidget);
      expect(find.text('3 days left'), findsOneWidget);
      expect(find.text('+124 −38'), findsOneWidget);
    });

    testWidgets('a long group shows its first rows until asked for more', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 2000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _buildTestApp(
          child: const SingleChildScrollView(child: AssignedWorkList()),
          accounts: [_accountZentao],
          work: [for (var i = 1; i <= 8; i++) _item('Item $i')],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AssignedWorkRow), findsNWidgets(5));

      await tester.tap(find.text('Show 3 more'));
      await tester.pumpAndSettle();
      expect(find.byType(AssignedWorkRow), findsNWidgets(8));

      await tester.tap(find.text('Show less'));
      await tester.pumpAndSettle();
      expect(find.byType(AssignedWorkRow), findsNWidgets(5));
    });

    testWidgets('with nothing assigned it says so', (tester) async {
      await tester.pumpWidget(
        _buildTestApp(
          child: const AssignedWorkList(),
          accounts: [_accountGithub],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No open work assigned to you'), findsOneWidget);
    });

    testWidgets('tapping an assigned work row opens its ticket', (
      tester,
    ) async {
      final navNotifier = _TestNavController();
      await tester.pumpWidget(
        _buildTestApp(
          child: const AssignedWorkList(),
          accounts: [_accountZentao],
          work: [_item('Review landing page copy')],
          navNotifier: navNotifier,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Review landing page copy'));
      await tester.pumpAndSettle();

      expect(navNotifier.currentState.openTicketId, 'Review landing page copy');
    });
  });

  group('Workspace Integrations', () {
    testWidgets('info box has text only and no checkbox', (tester) async {
      await tester.pumpWidget(
        _buildTestApp(
          child: const IntegrationsPage(accounts: SizedBox.shrink()),
          accounts: [_accountZentao],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Who can connect tools'), findsOneWidget);
      expect(
        find.text('Connections are shared by everyone in Mobile App.'),
        findsOneWidget,
      );
      expect(find.byType(Checkbox), findsNothing);
    });
  });

  group('Workspace Members & Nav Pane', () {
    testWidgets('members page displays ComingSoonView placeholder', (
      tester,
    ) async {
      await tester.pumpWidget(_buildTestApp(child: const MembersPage()));
      await tester.pumpAndSettle();

      expect(find.text('Members'), findsOneWidget);
      expect(
        find.text(
          'Members are coming soon. Connections are currently shared by everyone using this app.',
        ),
        findsOneWidget,
      );
    });

    testWidgets(
      'settings nav pane lists the settings pages and Integrations with the account count',
      (tester) async {
        final navNotifier = _TestNavController();

        await tester.pumpWidget(
          _buildTestApp(
            child: const SettingsNavPane(),
            accounts: [_accountZentao, _accountGithub],
            navNotifier: navNotifier,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('SETTINGS'), findsOneWidget);
        expect(find.text('Overview'), findsNothing);
        expect(find.text('2'), findsOneWidget); // accounts on Integrations

        await tester.tap(find.text('Integrations'));
        await tester.pumpAndSettle();
        expect(navNotifier.currentState.rail, const RailTarget.settings());
        expect(
          navNotifier.currentState.settingsSection,
          SettingsSection.integrations,
        );

        await tester.tap(find.text('General'));
        await tester.pumpAndSettle();
        expect(
          navNotifier.currentState.settingsSection,
          SettingsSection.general,
        );
      },
    );
  });
}
