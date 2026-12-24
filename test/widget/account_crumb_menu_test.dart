import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/app/shell/account_crumb_menu.dart';
import 'package:work_nexus/core/domain/entities/account.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/navigation/navigation_providers.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/l10n/app_localizations.dart';
import 'package:work_nexus/tools/zentao/zentao_module.dart';

const _first = Account(
  id: 'zt-1',
  workspaceId: 'ws',
  providerType: ProviderType.zentao,
  handle: 'north',
);
const _second = Account(
  id: 'zt-2',
  workspaceId: 'ws',
  providerType: ProviderType.zentao,
  handle: 'south',
);
const _bugs = SectionId('zentao.bugs');

class _Nav extends AppNavController {
  @override
  AppNavState build() => const AppNavState(
    rail: RailTarget.account('zt-1'),
    locations: {'zt-1': ToolLocation(section: _bugs)},
  );
}

void main() {
  testWidgets('picking the other account keeps the place on screen', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appNavProvider.overrideWith(_Nav.new)],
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
            body: Center(
              child: AccountCrumbMenu(
                account: _first,
                accounts: [_first, _second],
                module: ZentaoModule(),
                section: _bugs,
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('north'));
    await tester.pumpAndSettle();
    // The menu names both, the one on screen checked.
    expect(find.text('south'), findsOneWidget);
    await tester.tap(find.text('south'));
    await tester.pumpAndSettle();

    final nav = ProviderScope.containerOf(
      tester.element(find.byType(AccountCrumbMenu)),
    ).read(appNavProvider);
    expect(nav.rail, const RailTarget.account('zt-2'));
    expect(nav.locations['zt-2']?.section, _bugs);
  });
}
