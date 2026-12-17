import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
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
import 'package:work_nexus/tools/zentao/presentation/providers/zentao_card_extras_provider.dart';
import 'package:work_nexus/tools/zentao/presentation/widgets/zentao_board_card.dart';
import 'package:work_nexus/tools/zentao/presentation/widgets/zentao_card_parent.dart';

const _task = Ticket(
  id: 'acc1:task:13600',
  accountId: 'acc1',
  projectId: 'p1',
  providerType: ProviderType.zentao,
  externalKey: '13600',
  externalType: 'Task',
  title: 'dev cloud',
  body: '',
  priority: Priority.low,
  status: UnifiedStatus.todo,
  providerStatus: 'wait',
  sourceHash: 'hash',
  assignee: 'Tran',
);

void main() {
  Widget harness(
    Ticket ticket, {
    List<Ticket> synced = const [],
    double width = 256,
    Set<ZenTaoCardExtra> extras = const {ZenTaoCardExtra.parent},
  }) => ProviderScope(
    overrides: [
      zentaoCardExtrasProvider.overrideWith(() => _Extras(extras)),
      ticketsProvider.overrideWith((ref) => Stream.value(synced)),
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
        body: Center(
          child: SizedBox(width: width, child: ZenTaoBoardCard(ticket)),
        ),
      ),
    ),
  );

  testWidgets('a subtask card shows its parent task number and title', (
    tester,
  ) async {
    final subtask = _task.copyWith(
      providerEntity: const TicketProviderEntity.zentaoTask(
        parentId: '12964',
        parentName: 'Save assets from a cloud drive',
      ),
    );
    await tester.pumpWidget(harness(subtask));
    await tester.pumpAndSettle();

    expect(find.text('#12964'), findsOneWidget);
    expect(find.text('Save assets from a cloud drive'), findsOneWidget);
  });

  testWidgets('without a parent name it shows the synced parent title', (
    tester,
  ) async {
    final subtask = _task.copyWith(
      providerEntity: const TicketProviderEntity.zentaoTask(parentId: '12964'),
    );
    final parent = _task.copyWith(
      id: 'acc1:task:12964',
      title: 'Synced parent title',
    );
    await tester.pumpWidget(harness(subtask, synced: [parent]));
    await tester.pumpAndSettle();

    expect(find.text('#12964'), findsOneWidget);
    expect(find.text('Synced parent title'), findsOneWidget);
  });

  testWidgets('a task without a parent shows no parent line', (tester) async {
    await tester.pumpWidget(
      harness(
        _task.copyWith(providerEntity: const TicketProviderEntity.zentaoTask()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(ZenTaoCardParent), findsNothing);
  });

  testWidgets('the parent line waits for the Display menu', (tester) async {
    final subtask = _task.copyWith(
      providerEntity: const TicketProviderEntity.zentaoTask(
        parentId: '12964',
        parentName: 'Save assets from a cloud drive',
      ),
    );
    await tester.pumpWidget(harness(subtask, extras: const {}));
    await tester.pumpAndSettle();

    expect(find.byType(ZenTaoCardParent), findsNothing);
  });

  testWidgets('a narrow bug card fits its number, severity and age', (
    tester,
  ) async {
    final bug = _task.copyWith(
      id: 'acc1:bug:1768',
      externalKey: '1768',
      externalType: 'Bug',
      severity: 1,
      priority: Priority.urgent,
      updatedAt: DateTime.now().subtract(const Duration(days: 220)),
    );
    await tester.pumpWidget(
      harness(bug, width: 220, extras: const {ZenTaoCardExtra.updated}),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('220d ago'), findsOneWidget);
    expect(find.text('S1'), findsOneWidget);
  });
}

class _Extras extends ZenTaoCardExtrasController {
  _Extras(this.on);

  final Set<ZenTaoCardExtra> on;

  @override
  Set<ZenTaoCardExtra> build() => on;
}
