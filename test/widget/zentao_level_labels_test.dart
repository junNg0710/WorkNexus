import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/domain/entities/provider_entity.dart';
import 'package:work_nexus/core/domain/entities/ticket.dart';
import 'package:work_nexus/core/domain/value_objects/priority.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/domain/value_objects/unified_status.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/features/ticket_editor/presentation/widgets/editor_level_input.dart';
import 'package:work_nexus/l10n/app_localizations.dart';
import 'package:work_nexus/tools/zentao/presentation/detail/zentao_details_card.dart';
import 'package:work_nexus/tools/zentao/presentation/widgets/priority_bars.dart';

Ticket _bug({int severity = 1, Priority priority = Priority.urgent}) => Ticket(
  id: 'zt:bug:7',
  accountId: 'zt',
  projectId: 'p',
  providerType: ProviderType.zentao,
  externalKey: '7',
  externalType: 'Bug',
  title: 'A sample bug',
  body: '',
  priority: priority,
  status: UnifiedStatus.todo,
  providerStatus: 'active',
  sourceHash: 'h',
  severity: severity,
  providerEntity: const TicketProviderEntity.zentaoBug(),
);

Future<void> _pump(WidgetTester tester, Widget child) => tester.pumpWidget(
  ProviderScope(
    child: MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: AppL10n.localizationsDelegates,
      supportedLocales: AppL10n.supportedLocales,
      theme: buildAppTheme(
        variant: AppThemeVariant.light,
        surface: SurfaceStyle.outline,
        density: AppDensity.comfortable,
      ),
      home: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  ),
);

/// Priority and severity read P1…P4 and S1…S4, as in the List; their full
/// names are in tooltips and for screen readers.
void main() {
  testWidgets("a bug's Details show S1 and P1, named in full on hover", (
    tester,
  ) async {
    await _pump(tester, ZenTaoDetailsCard(ticket: _bug()));

    expect(find.text('S1'), findsOneWidget);
    expect(find.text('P1'), findsOneWidget);
    expect(find.text('Critical'), findsNothing);
    expect(find.text('Urgent'), findsNothing);
    expect(find.byTooltip('Severity 1, Critical'), findsOneWidget);
    // The bars and the code both name it.
    expect(find.byTooltip('Priority 1, Urgent'), findsWidgets);
    expect(find.bySemanticsLabel('Severity 1, Critical'), findsOneWidget);
  });

  testWidgets('hovering the priority shows its name once', (tester) async {
    await _pump(tester, ZenTaoDetailsCard(ticket: _bug()));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);

    for (final spot in [find.byType(PriorityBars), find.text('P1')]) {
      await mouse.moveTo(tester.getCenter(spot));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Priority 1, Urgent'), findsOneWidget);
      await mouse.moveTo(Offset.zero);
      await tester.pump(const Duration(seconds: 1));
    }
  });

  testWidgets('the other levels read the same way', (tester) async {
    await _pump(
      tester,
      ZenTaoDetailsCard(ticket: _bug(severity: 3, priority: Priority.low)),
    );

    expect(find.text('S3'), findsOneWidget);
    expect(find.text('P4'), findsOneWidget);
    expect(find.byTooltip('Severity 3, Minor'), findsOneWidget);
    expect(find.byTooltip('Priority 4, Low'), findsWidgets);
  });

  testWidgets("the form's priority pick reads P1 to P4", (tester) async {
    int? picked;
    await _pump(
      tester,
      EditorLevelInput(
        level: EditorLevel.priority,
        value: 3,
        onChanged: (v) => picked = v,
      ),
    );

    for (final code in ['P1', 'P2', 'P3', 'P4']) {
      expect(find.text(code), findsOneWidget);
    }
    expect(find.textContaining('Pri '), findsNothing);
    expect(find.byTooltip('Priority 1, Urgent'), findsOneWidget);
    expect(find.byTooltip('Priority 4, Low'), findsOneWidget);

    await tester.tap(find.text('P2'));
    expect(picked, 2);
  });

  testWidgets("the bug form's severity pick reads S1 to S4", (tester) async {
    int? picked;
    await _pump(
      tester,
      EditorLevelInput(
        level: EditorLevel.severity,
        value: 3,
        onChanged: (v) => picked = v,
      ),
    );

    for (final code in ['S1', 'S2', 'S3', 'S4']) {
      expect(find.text(code), findsOneWidget);
    }
    expect(find.text('Critical'), findsNothing);
    expect(find.byTooltip('Severity 1, Critical'), findsOneWidget);
    expect(find.byTooltip('Severity 4, Trivial'), findsOneWidget);

    await tester.tap(find.text('S1'));
    expect(picked, 1);
  });
}
