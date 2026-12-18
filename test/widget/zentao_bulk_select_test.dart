import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/domain/entities/ticket.dart';
import 'package:work_nexus/core/domain/value_objects/priority.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/domain/value_objects/unified_status.dart';
import 'package:work_nexus/core/navigation/navigation_providers.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/l10n/app_localizations.dart';
import 'package:work_nexus/tools/zentao/presentation/providers/zentao_selection_providers.dart';
import 'package:work_nexus/tools/zentao/presentation/widgets/zentao_bulk_bar.dart';
import 'package:work_nexus/tools/zentao/presentation/widgets/zentao_select_cell.dart';
import 'package:work_nexus/tools/zentao/presentation/widgets/zentao_task_row.dart';

Ticket _task(String key) => Ticket(
  id: 'zt:task:$key',
  accountId: 'acc-1',
  projectId: 'proj-1',
  providerType: ProviderType.zentao,
  externalKey: key,
  externalType: 'task',
  title: 'Task $key',
  body: '',
  priority: Priority.medium,
  status: UnifiedStatus.todo,
  providerStatus: 'wait',
  sourceHash: key,
);

void main() {
  final rows = [_task('1'), _task('2')];

  Future<ProviderContainer> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      ProviderScope(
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
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ZenTaoBulkCaption(
                  rows: rows,
                  bugs: false,
                  idle: const Text('2 tasks'),
                ),
                ZenTaoSelectAllCell(rows: rows, bugs: false),
                for (final t in rows) ZenTaoTaskRow(ticket: t),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(tester.element(find.byType(Column)));
  }

  Finder rowCell(int i) => find.descendant(
    of: find.byType(ZenTaoTaskRow).at(i),
    matching: find.byType(ZenTaoSelectCell),
  );

  testWidgets('ticking a row picks it without opening the ticket', (
    tester,
  ) async {
    final container = await pump(tester);
    expect(find.text('2 tasks'), findsOneWidget);

    await tester.tap(rowCell(1));
    await tester.pumpAndSettle();

    expect(container.read(zentaoSelectionProvider(false)), {'zt:task:2'});
    expect(container.read(openTicketIdProvider), isNull);
    expect(find.text('1 selected'), findsOneWidget);
    expect(find.text('Assign'), findsOneWidget);

    await tester.tap(find.text('Clear selection'));
    await tester.pumpAndSettle();

    expect(container.read(zentaoSelectionProvider(false)), isEmpty);
    expect(find.text('2 tasks'), findsOneWidget);
  });

  testWidgets('the header ticks every row, then unticks them', (tester) async {
    final container = await pump(tester);
    final all = find.byType(ZenTaoSelectAllCell);

    await tester.tap(rowCell(0));
    await tester.pumpAndSettle();
    await tester.tap(all);
    await tester.pumpAndSettle();

    expect(container.read(zentaoSelectionProvider(false)), {
      'zt:task:1',
      'zt:task:2',
    });
    expect(find.text('2 selected'), findsOneWidget);

    await tester.tap(all);
    await tester.pumpAndSettle();

    expect(container.read(zentaoSelectionProvider(false)), isEmpty);
  });
}
