import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/domain/entities/provider_entity.dart';
import 'package:work_nexus/core/domain/entities/ticket.dart';
import 'package:work_nexus/core/domain/value_objects/priority.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/domain/value_objects/unified_status.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/core/tools/tool_module.dart';
import 'package:work_nexus/core/tools/tool_registry_provider.dart';
import 'package:work_nexus/core/widgets/priority_bars.dart';
import 'package:work_nexus/features/chat/domain/usecases/describe_ticket_facts.dart';
import 'package:work_nexus/features/chat/presentation/widgets/ticket_fact_parts.dart';
import 'package:work_nexus/features/chat/presentation/widgets/ticket_fact_rows.dart';
import 'package:work_nexus/l10n/app_localizations.dart';

final _moduleName = Provider<String?>((ref) => 'Mobile/Notifications');

class _Module extends ToolModule {
  const _Module();

  @override
  ProviderType get providerType => ProviderType.zentao;

  @override
  SectionId get defaultSection => const SectionId('bugs');

  @override
  ProviderListenable<String?>? moduleName(Ticket ticket) => _moduleName;
}

String _day(int fromToday) {
  final d = DateTime.now().add(Duration(days: fromToday));
  return '${d.year}-${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}

Ticket _ticket(
  TicketProviderEntity entity, {
  String status = 'active',
  UnifiedStatus unified = UnifiedStatus.todo,
}) => Ticket(
  id: 'zt:1',
  accountId: 'zt',
  projectId: 'zt:p',
  providerType: ProviderType.zentao,
  externalKey: '1',
  externalType: entity is ZenTaoBugEntity ? 'bug' : 'task',
  title: 'A sample ticket',
  body: '',
  priority: Priority.urgent,
  status: unified,
  providerStatus: status,
  sourceHash: '',
  providerEntity: entity,
);

void main() {
  Future<void> pump(WidgetTester tester, Ticket ticket) async {
    final facts = const DescribeTicketFacts()(ticket);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          toolRegistryProvider.overrideWithValue(const {
            ProviderType.zentao: _Module(),
          }),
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
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 420,
                child: facts == null
                    ? null
                    : TicketFactRows(ticket: ticket, facts: facts),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Color colorOf(WidgetTester tester, String text) =>
      tester.widget<Text>(find.text(text)).style!.color!;

  testWidgets('a bug: severity, priority, module, type and when it is due, '
      'then where it happened and who opened it', (tester) async {
    await pump(
      tester,
      _ticket(
        TicketProviderEntity.zentaoBug(
          severity: 1,
          module: '12',
          bugType: 'codeerror',
          os: 'android',
          openedBuild: '4.8-312',
          openedBy: 'Sample Tester',
          openedDate: DateTime.now().subtract(const Duration(days: 1)),
          deadline: _day(0),
        ),
      ),
    );
    for (final text in [
      'S1',
      'P1',
      'Notifications',
      'Code error',
      'Due today',
      'Android, build 4.8-312',
      'Opened by Sample Tester, 1 day ago',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.byType(PriorityBars), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => w is Tooltip && w.message == 'Mobile/Notifications',
      ),
      findsOneWidget,
    );
    // Due and the opener stand at the right edge.
    expect(tester.getTopRight(find.text('Due today')).dx, closeTo(420, 1));
    expect(
      tester.getTopRight(find.text('Opened by Sample Tester, 1 day ago')).dx,
      closeTo(420, 1),
    );
    final today = colorOf(tester, 'Due today');
    expect(today.r, greaterThan(today.b), reason: 'the warning colour');
  });

  testWidgets('late in the error colour, later on quietly', (tester) async {
    await pump(
      tester,
      _ticket(TicketProviderEntity.zentaoBug(severity: 2, deadline: _day(-2))),
    );
    final late = colorOf(tester, '2 days late');
    expect(late.r, greaterThan(late.g * 1.5));

    await pump(
      tester,
      _ticket(
        TicketProviderEntity.zentaoBug(
          severity: 2,
          bugType: 'codeerror',
          deadline: _day(9),
        ),
      ),
    );
    expect(
      tester.widget<Text>(find.textContaining('Due ')).style!.color,
      colorOf(tester, 'Code error'),
    );
  });

  testWidgets('a task: priority, module, type, due, then its hours on a '
      'short bar and its subtasks', (tester) async {
    await pump(
      tester,
      _ticket(
        TicketProviderEntity.zentaoTask(
          module: '3',
          taskType: 'misc',
          consumed: 11,
          left: 6,
          isParent: true,
          subtasks: [
            for (var i = 0; i < 5; i++)
              TicketSubtask(id: '$i', title: 't$i', status: UnifiedStatus.todo),
          ],
          deadline: _day(3),
        ),
      ),
    );
    expect(find.text('P1'), findsOneWidget);
    expect(find.text('S1'), findsNothing);
    expect(find.text('Notifications'), findsOneWidget);
    expect(find.text('11h logged, 6h left'), findsOneWidget);
    expect(find.text('5 subtasks'), findsOneWidget);
    final bar = tester.getSize(find.byType(TaskHoursBar));
    expect(bar.width, 56);
    final logged = tester
        .getSize(
          find.descendant(
            of: find.byType(TaskHoursBar),
            matching: find.descendant(
              of: find.byType(FractionallySizedBox),
              matching: find.byType(DecoratedBox),
            ),
          ),
        )
        .width;
    expect(logged, closeTo(56 * 11 / 17, 0.5));
  });

  testWidgets('leaves out what ZenTao did not say', (tester) async {
    await pump(tester, _ticket(const TicketProviderEntity.zentaoTask()));
    expect(find.text('P1'), findsOneWidget);
    expect(find.byType(TaskHoursBar), findsNothing);
    expect(find.textContaining('Due'), findsNothing);
    expect(find.textContaining('subtask'), findsNothing);
    expect(find.text('Notifications'), findsNothing, reason: 'no module');
    // Only the first row is left.
    final context = tester.element(find.byType(TicketFactRows));
    expect(
      tester.getSize(find.byType(TicketFactRows)).height,
      TicketFactRows.rowHeight(context),
    );
  });

  testWidgets('a long module and type give way; the due date does not', (
    tester,
  ) async {
    await pump(
      tester,
      _ticket(
        TicketProviderEntity.zentaoBug(
          severity: 3,
          module: '12',
          bugType: 'standard',
          deadline: _day(-30),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    final late = tester.renderObject<RenderParagraph>(
      find.text('30 days late'),
    );
    expect(late.didExceedMaxLines, isFalse);
  });
}
