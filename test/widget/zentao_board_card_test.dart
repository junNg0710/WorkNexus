import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:work_nexus/core/di/providers.dart';
import 'package:work_nexus/core/domain/entities/provider_entity.dart';
import 'package:work_nexus/core/domain/entities/ticket.dart';
import 'package:work_nexus/core/domain/value_objects/priority.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/domain/value_objects/translation_state.dart';
import 'package:work_nexus/core/domain/value_objects/unified_status.dart';
import 'package:work_nexus/core/navigation/navigation_providers.dart';
import 'package:work_nexus/core/settings/app_settings.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/features/translation/presentation/translation_providers.dart';
import 'package:work_nexus/l10n/app_localizations.dart';
import 'package:work_nexus/tools/zentao/presentation/widgets/zentao_board_card.dart';

String _inDays(int d) {
  final x = DateTime.now().add(Duration(days: d));
  String two(int n) => n.toString().padLeft(2, '0');
  return '${x.year}-${two(x.month)}-${two(x.day)}';
}

Ticket _bug({String status = 'active', String? deadline, String? assignee}) =>
    Ticket(
      id: 'a:bug:7',
      accountId: 'a',
      projectId: 'a:p',
      providerType: ProviderType.zentao,
      externalKey: '7',
      externalType: 'Bug',
      title: 'Totals are wrong with two taxes',
      body: '',
      priority: Priority.high,
      status: UnifiedStatus.todo,
      providerStatus: status,
      sourceHash: '',
      assignee: assignee,
      severity: 2,
      providerEntity: ZenTaoBugEntity(
        openedByHandle: 'binh',
        confirmed: 1,
        deadline: deadline,
      ),
    );

Widget _harness(Ticket ticket) => ProviderScope(
  overrides: [
    ticketsProvider.overrideWith((ref) => Stream.value(const [])),
    lookupsProvider.overrideWithValue((
      accounts: const {},
      workspaces: const {},
      projects: const {},
    )),
    initialAppSettingsProvider.overrideWithValue(const AppSettings()),
    openTicketIdProvider.overrideWithValue(null),
    translationStatusProvider(
      ticket.id,
    ).overrideWithValue((state: TranslationState.none, record: null)),
  ],
  child: MaterialApp(
    locale: const Locale('en'),
    theme: buildAppTheme(
      variant: AppThemeVariant.light,
      surface: SurfaceStyle.outline,
      density: AppDensity.comfortable,
    ),
    localizationsDelegates: AppL10n.localizationsDelegates,
    supportedLocales: AppL10n.supportedLocales,
    home: Scaffold(
      body: Center(child: SizedBox(width: 280, child: ZenTaoBoardCard(ticket))),
    ),
  ),
);

void main() {
  setUpAll(() => initializeDateFormatting('en'));

  testWidgets('hovering brings up the tick and "⋯" without moving a thing', (
    tester,
  ) async {
    await tester.pumpWidget(_harness(_bug(assignee: 'an')));
    await tester.pumpAndSettle();
    final before = tester.getSize(find.byType(ZenTaoBoardCard));
    expect(find.byTooltip('More actions for #7'), findsNothing);

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(find.byType(ZenTaoBoardCard)));
    await tester.pumpAndSettle();

    expect(find.byTooltip('More actions for #7'), findsOneWidget);
    expect(tester.getSize(find.byType(ZenTaoBoardCard)), before);
    await mouse.removePointer();
  });

  testWidgets('"⋯" offers opening, moving on, assigning and copying', (
    tester,
  ) async {
    await tester.pumpWidget(_harness(_bug(assignee: 'an')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byType(ZenTaoBoardCard),
      buttons: kSecondaryMouseButton,
    );
    await tester.pumpAndSettle();

    for (final item in ['Open', 'Resolve', 'Assign', 'Copy title']) {
      expect(find.text(item), findsOneWidget, reason: item);
    }
  });

  testWidgets('an open bug past its day is late; a resolved one is not', (
    tester,
  ) async {
    await tester.pumpWidget(_harness(_bug(deadline: _inDays(-2))));
    await tester.pumpAndSettle();
    expect(find.text('2 days late'), findsOneWidget);

    await tester.pumpWidget(
      _harness(_bug(status: 'resolved', deadline: _inDays(-2))),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('late'), findsNothing);
  });

  testWidgets('ZenTao\'s empty deadline shows no date', (tester) async {
    await tester.pumpWidget(_harness(_bug(deadline: '0000-00-00')));
    await tester.pumpAndSettle();
    expect(find.textContaining('late'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
