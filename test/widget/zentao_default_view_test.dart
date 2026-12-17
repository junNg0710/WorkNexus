import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/domain/entities/account.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/navigation/navigation_providers.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/l10n/app_localizations.dart';
import 'package:work_nexus/shared/board/domain/value_objects/saved_view.dart';
import 'package:work_nexus/shared/board/presentation/providers/filter_providers.dart';
import 'package:work_nexus/tools/zentao/presentation/providers/zentao_board_providers.dart';
import 'package:work_nexus/tools/zentao/presentation/sections/zentao_tasks_section.dart';

const _testAccount = Account(
  id: 'acc-zt',
  workspaceId: 'ws-1',
  providerType: ProviderType.zentao,
  handle: 'tester',
);

void main() {
  test(
    'FilterController defaults to SavedView.all for zentao.tasks and zentao.bugs',
    () {
      final container = ProviderContainer(
        overrides: [
          appNavProvider.overrideWith(() => _TestNavNotifier('zentao.tasks')),
        ],
      );
      addTearDown(container.dispose);

      expect(container.read(filterStateProvider).savedView, SavedView.all);

      // Switch to zentao.bugs
      container.read(filterStateProvider.notifier).openBoard('zentao.bugs');
      expect(container.read(filterStateProvider).savedView, SavedView.all);
    },
  );

  testWidgets('ZentaoTasksSection opens on All, with Related to me beside it', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    const initialNav = AppNavState(
      rail: RailTarget.account('acc-zt'),
      locations: {'acc-zt': ToolLocation(section: SectionId('zentao.tasks'))},
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appNavProvider.overrideWith(
            () => _TestNavNotifier('zentao.tasks', initialNav),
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
          home: const Scaffold(
            body: ZentaoTasksSection(
              account: _testAccount,
              location: ToolLocation(section: SectionId('zentao.tasks')),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Verify "Related to me" and "All" exist
    expect(find.text('Related to me'), findsOneWidget);
    expect(find.text('All'), findsOneWidget);
    expect(find.text('Due this week'), findsOneWidget);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(ZentaoTasksSection)),
    );

    // Due this week is the task page's own: the bug page stays on All.
    await tester.tap(find.text('Due this week'));
    await tester.pump();
    expect(container.read(zentaoDueThisWeekProvider(false)), isTrue);
    expect(container.read(zentaoDueThisWeekProvider(true)), isFalse);

    // The search filters the board in place and follows its filter.
    await tester.enterText(find.byType(TextField), '#42');
    await tester.pump();
    expect(container.read(filterStateProvider).search, '#42');
    container.read(filterStateProvider.notifier).clearAll();
    await tester.pump();
    expect(find.text('#42'), findsNothing);

    await tester.tap(find.text('All'));
    await tester.pump();
    expect(container.read(zentaoDueThisWeekProvider(false)), isFalse);
  });
}

class _TestNavNotifier extends AppNavController {
  _TestNavNotifier(this.sectionKey, [this.initialState]);

  final String sectionKey;
  final AppNavState? initialState;

  @override
  AppNavState build() =>
      initialState ??
      AppNavState(
        rail: const RailTarget.account('acc-zt'),
        locations: {'acc-zt': ToolLocation(section: SectionId(sectionKey))},
      );
}
