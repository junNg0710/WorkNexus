import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/di/providers.dart';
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
import 'package:work_nexus/tools/zentao/presentation/providers/zentao_selection_providers.dart';
import 'package:work_nexus/tools/zentao/presentation/widgets/zentao_board_card.dart';
import 'package:work_nexus/tools/zentao/presentation/widgets/zentao_bulk_bar.dart';
import 'package:work_nexus/tools/zentao/presentation/widgets/zentao_select_cell.dart';

Ticket _bug(String key, {DateTime? updatedAt}) => Ticket(
  id: 'acc1:bug:$key',
  accountId: 'acc1',
  projectId: 'p1',
  providerType: ProviderType.zentao,
  externalKey: key,
  externalType: 'Bug',
  title: 'Bug $key',
  body: '',
  priority: Priority.low,
  status: UnifiedStatus.todo,
  providerStatus: 'active',
  sourceHash: key,
  updatedAt: updatedAt,
);

void main() {
  // One with an age for the tick to sit over, one without.
  final cards = [
    _bug('1', updatedAt: DateTime.now().subtract(const Duration(hours: 3))),
    _bug('2'),
  ];

  Future<ProviderContainer> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1000, 700);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ticketsProvider.overrideWith((ref) => Stream.value(cards)),
          lookupsProvider.overrideWithValue((
            accounts: const {},
            workspaces: const {},
            projects: const {},
          )),
          initialAppSettingsProvider.overrideWithValue(const AppSettings()),
          for (final t in cards)
            translationStatusProvider(
              t.id,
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
            body: ZenTaoBoardBulkLayer(
              tickets: cards,
              bugs: true,
              // Cards at their own height, as in a board column's list.
              child: SingleChildScrollView(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final t in cards)
                      SizedBox(width: 256, child: ZenTaoBoardCard(t)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(
      tester.element(find.byType(ZenTaoBoardBulkLayer)),
    );
  }

  testWidgets('hovering shows the tick without resizing the card', (
    tester,
  ) async {
    final container = await pump(tester);
    final card = find.byType(ZenTaoBoardCard);
    final before = [for (var i = 0; i < 2; i++) tester.getSize(card.at(i))];

    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);

    for (var i = 0; i < 2; i++) {
      await gesture.moveTo(tester.getCenter(card.at(i)));
      await tester.pumpAndSettle();
      final tick = find.descendant(
        of: card.at(i),
        matching: find.byType(ZenTaoSelectCell),
      );
      expect(tick, findsOneWidget);
      expect(tester.getSize(card.at(i)), before[i]);
    }

    // The tick over the age takes the click.
    await gesture.moveTo(tester.getCenter(card.at(0)));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: card.at(0), matching: find.byType(ZenTaoSelectCell)),
    );
    await tester.pumpAndSettle();
    expect(container.read(zentaoSelectionProvider(true)), {'acc1:bug:1'});
    expect(tester.getSize(card.at(1)), before[1]);
  });

  testWidgets('a plain click still opens the card, ticking nothing', (
    tester,
  ) async {
    final container = await pump(tester);
    expect(find.byType(ZenTaoSelectCell), findsNothing);

    await tester.tap(find.text('Bug 1'));
    await tester.pumpAndSettle();

    expect(container.read(openTicketIdProvider), 'acc1:bug:1');
    expect(container.read(zentaoSelectionProvider(true)), isEmpty);
    expect(find.text('Clear selection'), findsNothing);
  });

  testWidgets('Cmd-click ticks a card; then every card offers its tick', (
    tester,
  ) async {
    final container = await pump(tester);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.tap(find.text('Bug 1'));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await tester.pumpAndSettle();

    expect(container.read(openTicketIdProvider), isNull);
    expect(container.read(zentaoSelectionProvider(true)), {'acc1:bug:1'});
    expect(find.byType(ZenTaoSelectCell), findsNWidgets(2));
    expect(find.text('1 selected'), findsOneWidget);

    await tester.tap(find.byType(ZenTaoSelectCell).at(1));
    await tester.pumpAndSettle();
    expect(find.text('2 selected'), findsOneWidget);

    await tester.tap(find.text('Clear selection'));
    await tester.pumpAndSettle();
    expect(container.read(zentaoSelectionProvider(true)), isEmpty);
    expect(find.byType(ZenTaoSelectCell), findsNothing);
    expect(find.text('Clear selection'), findsNothing);
  });
}
