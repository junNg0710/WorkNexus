import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/domain/entities/provider_entity.dart';
import 'package:work_nexus/core/domain/entities/ticket.dart';
import 'package:work_nexus/core/domain/value_objects/priority.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/domain/value_objects/unified_status.dart';
import 'package:work_nexus/core/domain/value_objects/zentao_task_column.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/l10n/app_localizations.dart';
import 'package:work_nexus/tools/zentao/domain/usecases/build_zentao_list_bands.dart';
import 'package:work_nexus/tools/zentao/domain/value_objects/zentao_list_group.dart';
import 'package:work_nexus/tools/zentao/presentation/list/zentao_list_band_end.dart';
import 'package:work_nexus/tools/zentao/presentation/list/zentao_list_band_header.dart';
import 'package:work_nexus/tools/zentao/presentation/list/zentao_list_header.dart';
import 'package:work_nexus/tools/zentao/presentation/list/zentao_list_row.dart';
import 'package:work_nexus/tools/zentao/presentation/list/zentao_list_view.dart';
import 'package:work_nexus/tools/zentao/presentation/providers/zentao_list_provider.dart';

Ticket _task(String key, {String status = 'wait'}) => Ticket(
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
  providerStatus: status,
  sourceHash: key,
  providerEntity: const TicketProviderEntity.zentaoTask(),
);

ZenTaoListBand<Enum> _band(
  ZenTaoTaskColumn column,
  List<Ticket> tickets, {
  bool more = false,
}) => ZenTaoListBand(
  group: ZenTaoListGroup.status,
  column: column,
  tickets: tickets,
  more: more,
  hoursLeft: 0,
);

/// The List: its column heads stay put, each band's heading stays at the
/// top while that band's rows scroll under it, and a band folds.
void main() {
  final waiting = [for (var i = 1; i <= 30; i++) _task('$i')];
  final doing = [for (var i = 31; i <= 40; i++) _task('$i', status: 'doing')];
  final closed = [_task('41', status: 'closed')];
  final model = ZenTaoList<Enum>(
    bands: [
      _band(ZenTaoTaskColumn.notStarted, waiting),
      _band(ZenTaoTaskColumn.inProgress, doing),
      _band(ZenTaoTaskColumn.closed, closed),
    ],
    tickets: [...waiting, ...doing, ...closed],
  );

  Future<void> pump(WidgetTester tester, {ZenTaoList<Enum>? list}) async {
    tester.view.physicalSize = const Size(1200, 600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [zentaoListProvider(false).overrideWithValue(list ?? model)],
        child: MaterialApp(
          locale: const Locale('en'),
          theme: buildAppTheme(
            variant: AppThemeVariant.dark,
            surface: SurfaceStyle.outline,
            density: AppDensity.comfortable,
          ),
          localizationsDelegates: AppL10n.localizationsDelegates,
          supportedLocales: AppL10n.supportedLocales,
          home: const Scaffold(body: ZenTaoListView(bugs: false, room: 1200)),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  // A row's title is one rich text after its number.
  Finder row(String key) => find.textContaining(RegExp('Task $key\$'));

  Finder band(String name) => find.ancestor(
    of: find.text(name),
    matching: find.byType(ZenTaoListBandHeader),
  );

  testWidgets("a band's heading stays under the column heads as it scrolls", (
    tester,
  ) async {
    await pump(tester);
    final heads = tester.getRect(find.byType(ZenTaoListHeader));
    expect(tester.getRect(band('Not started')).top, heads.bottom);
    expect(row('1'), findsOneWidget);

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -400));
    await tester.pumpAndSettle();

    expect(tester.getRect(find.byType(ZenTaoListHeader)), heads);
    expect(tester.getRect(band('Not started')).top, heads.bottom);
    expect(row('1'), findsNothing);
  });

  testWidgets('a band folds and opens; Closed starts folded', (tester) async {
    await pump(tester);
    expect(row('41'), findsNothing);
    expect(row('1'), findsOneWidget);

    await tester.tap(band('Not started'));
    await tester.pumpAndSettle();

    expect(row('1'), findsNothing);
    expect(row('31'), findsOneWidget);

    await tester.tap(band('Closed'));
    await tester.pumpAndSettle();

    // Below the fold of the screen, but built.
    expect(
      find.textContaining(RegExp(r'Task 41$'), skipOffstage: false),
      findsOneWidget,
    );
    expect(
      find.byType(ZenTaoListRow, skipOffstage: false),
      findsNWidgets(doing.length + 1),
    );
  });

  testWidgets('a quiet band with no rows yet starts open, which loads it', (
    tester,
  ) async {
    await pump(
      tester,
      list: ZenTaoList<Enum>(
        bands: [
          _band(ZenTaoTaskColumn.notStarted, waiting),
          _band(ZenTaoTaskColumn.closed, const [], more: true),
        ],
        tickets: waiting,
      ),
    );
    await tester.tap(band('Not started'));
    await tester.pumpAndSettle();

    expect(find.byType(ZenTaoListBandEnd, skipOffstage: false), findsOneWidget);
  });
}
