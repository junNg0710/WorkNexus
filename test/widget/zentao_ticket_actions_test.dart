import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart'
    show FlutterQuillLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:work_nexus/core/di/providers.dart';
import 'package:work_nexus/core/domain/adapters/provider_adapter.dart';
import 'package:work_nexus/core/domain/adapters/zentao_workflow_service.dart';
import 'package:work_nexus/core/domain/entities/provider_entity.dart';
import 'package:work_nexus/core/domain/entities/ticket.dart';
import 'package:work_nexus/core/domain/value_objects/priority.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/domain/value_objects/unified_status.dart';
import 'package:work_nexus/core/domain/value_objects/zentao_action.dart';
import 'package:work_nexus/core/domain/value_objects/zentao_task_action_input.dart';
import 'package:work_nexus/core/error/result.dart';
import 'package:work_nexus/core/navigation/navigation_providers.dart';
import 'package:work_nexus/core/navigation/send_to_chat.dart';
import 'package:work_nexus/core/navigation/ticket_editor_route.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/core/tools/tool_registry_provider.dart';
import 'package:work_nexus/core/widgets/app_button.dart';
import 'package:work_nexus/l10n/app_localizations.dart';
import 'package:work_nexus/shared/detail/presentation/widgets/action_dialog_scaffold.dart';
import 'package:work_nexus/shared/detail/presentation/widgets/detail_header_more_button.dart';
import 'package:work_nexus/tools/zentao/presentation/detail/zentao_ticket_actions.dart';
import 'package:work_nexus/tools/zentao/zentao_module.dart';

class _MockWorkflow extends Mock implements ZenTaoWorkflowService {}

Ticket _ticket(
  String type,
  String raw, {
  TicketProviderEntity? entity,
  UnifiedStatus status = UnifiedStatus.inprogress,
  String? url,
}) => Ticket(
  id: 'zt:12',
  accountId: 'zt',
  projectId: 'zt:P',
  providerType: ProviderType.zentao,
  externalKey: '12',
  externalType: type,
  title: 't',
  body: '',
  priority: Priority.medium,
  status: status,
  providerStatus: raw,
  sourceHash: 'h',
  providerEntity: entity,
  url: url,
);

void main() {
  late _MockWorkflow workflow;

  setUpAll(() {
    registerFallbackValue(_ticket('Task', 'doing'));
    registerFallbackValue(ZenTaoTaskAction.start);
    registerFallbackValue(const ZenTaoTaskActionInput());
  });

  setUp(() {
    workflow = _MockWorkflow();
    when(
      () => workflow.runTaskAction(any(), any(), any()),
    ).thenAnswer((_) async => const Ok(null));
  });

  Future<void> pump(
    WidgetTester tester,
    Ticket ticket, {
    SendToChat? sendToChat,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          toolRegistryProvider.overrideWithValue(const {
            ProviderType.zentao: ZentaoModule(),
          }),
          sendToChatProvider.overrideWithValue(sendToChat),
          zenTaoWorkflowServiceProvider.overrideWithValue(workflow),
          providerUsersProvider.overrideWith(
            (ref, id) async => const <ProviderUser>[],
          ),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          theme: buildAppTheme(
            variant: AppThemeVariant.light,
            surface: SurfaceStyle.outline,
            density: AppDensity.comfortable,
          ),
          localizationsDelegates: const [
            ...AppL10n.localizationsDelegates,
            FlutterQuillLocalizations.delegate,
          ],
          supportedLocales: AppL10n.supportedLocales,
          home: Scaffold(
            body: Column(
              children: [
                DetailHeaderMoreButton(ticket: ticket),
                ZenTaoActions(ticket: ticket),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openMore(WidgetTester tester) async {
    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
  }

  testWidgets('a task in progress offers what ZenTao allows', (tester) async {
    await pump(
      tester,
      _ticket('Task', 'doing', entity: const TicketProviderEntity.zentaoTask()),
    );

    // Finishing moves it on, so it is the main button; pausing sits beside
    // it, and what is used now and then waits in "⋯".
    expect(find.widgetWithText(AppButton, 'Finish'), findsOneWidget);
    expect(find.text('Assign'), findsOneWidget);
    expect(find.text('Pause'), findsOneWidget);
    for (final label in ['Cancel task', 'Clone task', 'Report bug']) {
      expect(find.text(label), findsNothing, reason: label);
    }

    await openMore(tester);
    for (final label in ['Cancel task', 'Clone task', 'Report bug']) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    expect(find.text('Start'), findsNothing);
    expect(find.text('Close'), findsNothing);
  });

  testWidgets('an unconfirmed bug is confirmed first', (tester) async {
    await pump(tester, _ticket('Bug', 'active', status: UnifiedStatus.inbox));

    expect(find.widgetWithText(AppButton, 'Confirm'), findsOneWidget);
    expect(find.text('Resolve'), findsOneWidget);
  });

  testWidgets('a closed bug can only be reopened', (tester) async {
    await pump(tester, _ticket('Bug', 'closed'));

    expect(find.text('Activate'), findsOneWidget);
    expect(find.text('Assign'), findsNothing);
    expect(find.text('Resolve'), findsNothing);
  });

  testWidgets('finishing asks for the hours worked, then sends them', (
    tester,
  ) async {
    final task = _ticket(
      'Task',
      'doing',
      entity: const TicketProviderEntity.zentaoTask(consumed: 0),
    );
    await pump(tester, task);

    await tester.tap(find.text('Finish'));
    await tester.pumpAndSettle();
    expect(find.text('Finish #12'), findsOneWidget);
    expect(
      find.text('Enter the hours worked — none are logged yet'),
      findsOneWidget,
    );

    final hours = find.descendant(
      of: find.byType(ActionScaffold),
      matching: find.byType(TextField),
    );
    await tester.enterText(hours.first, '2,5');
    await tester.pump();
    expect(
      find.text('Enter the hours worked — none are logged yet'),
      findsNothing,
    );

    await tester.tap(find.text('Finish').last);
    await tester.pumpAndSettle();

    final input =
        verify(
              () => workflow.runTaskAction(
                task,
                ZenTaoTaskAction.finish,
                captureAny(),
              ),
            ).captured.single
            as ZenTaoTaskActionInput;
    expect(input.spent, 2.5);
    expect(find.text('Finish #12: done'), findsOneWidget);
  });

  testWidgets('finishing asks what the ZenTao finish form does', (
    tester,
  ) async {
    final began = DateTime(2026, 10, 13, 17, 48);
    final task = _ticket(
      'Task',
      'doing',
      entity: TicketProviderEntity.zentaoTask(
        consumed: 16,
        realStarted: began,
        openedByHandle: 'evan',
      ),
    );
    await pump(tester, task);

    await tester.tap(find.text('Finish'));
    await tester.pumpAndSettle();
    // Field labels are shown in capitals.
    for (final label in ['ACTUAL BEGIN', 'ACTUAL END', 'FILES', 'NOTE']) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    // A begin already recorded is shown, not changed.
    expect(find.text('2026-10-13 17:48'), findsOneWidget);

    await tester.enterText(
      find
          .descendant(
            of: find.byType(ActionScaffold),
            matching: find.byType(TextField),
          )
          .first,
      '2',
    );
    await tester.pump();
    expect(find.text('16 h logged so far · 18 h in total'), findsOneWidget);

    await tester.tap(find.text('Finish').last);
    await tester.pumpAndSettle();

    final input =
        verify(
              () => workflow.runTaskAction(
                task,
                ZenTaoTaskAction.finish,
                captureAny(),
              ),
            ).captured.single
            as ZenTaoTaskActionInput;
    // As in ZenTao, a finished task goes back to its creator by default.
    expect(input.assignee, 'evan');
    expect(input.began, began);
    expect(input.ended, isNotNull);
  });

  testWidgets('starting asks when work really began', (tester) async {
    await pump(
      tester,
      _ticket(
        'Task',
        'wait',
        status: UnifiedStatus.todo,
        entity: const TicketProviderEntity.zentaoTask(),
      ),
    );

    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    expect(find.text('ACTUAL BEGIN'), findsOneWidget);
    expect(find.text('ACTUAL END'), findsNothing);
    expect(find.text('FILES'), findsNothing);
  });

  testWidgets('a task starts a subtask of itself in the editor', (
    tester,
  ) async {
    await pump(
      tester,
      _ticket(
        'Task',
        'doing',
        entity: const TicketProviderEntity.zentaoTask(execution: '31'),
      ),
    );
    await openMore(tester);
    expect(find.text('Report bug'), findsOneWidget);

    await tester.tap(find.text('Add subtask'));
    await tester.pumpAndSettle();

    final container = ProviderScope.containerOf(
      tester.element(find.byType(ZenTaoActions)),
    );
    expect(
      container.read(ticketEditorProvider),
      const NewTaskRoute(accountId: 'zt', executionId: '31', parentId: '12'),
    );
  });

  testWidgets('deleting asks first, then deletes and closes the panel', (
    tester,
  ) async {
    final bug = _ticket('Bug', 'active');
    when(
      () => workflow.deleteTicket(any()),
    ).thenAnswer((_) async => const Ok(null));
    await pump(tester, bug);

    await openMore(tester);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Delete #12?'), findsOneWidget);
    verifyNever(() => workflow.deleteTicket(any()));

    await tester.tap(find.widgetWithText(AppButton, 'Delete'));
    await tester.pumpAndSettle();
    verify(() => workflow.deleteTicket(bug)).called(1);
    expect(find.text('Deleted #12'), findsOneWidget);
  });

  testWidgets('a story offers no delete', (tester) async {
    await pump(tester, _ticket('Story', 'active'));
    await openMore(tester);
    expect(find.text('Refresh'), findsOneWidget);
    expect(find.text('Delete'), findsNothing);
  });

  testWidgets('a bug is copied in its product', (tester) async {
    await pump(
      tester,
      _ticket(
        'Bug',
        'active',
        entity: const TicketProviderEntity.zentaoBug(product: '4'),
      ),
    );

    await openMore(tester);
    await tester.tap(find.text('Clone bug'));
    await tester.pumpAndSettle();

    final container = ProviderScope.containerOf(
      tester.element(find.byType(ZenTaoActions)),
    );
    expect(
      container.read(ticketEditorProvider),
      const NewBugRoute(accountId: 'zt', productId: '4', copyOf: '12'),
    );
    expect(container.read(openTicketIdProvider), isNull);
  });

  testWidgets('a task is cloned from the ⋯ menu', (tester) async {
    await pump(
      tester,
      _ticket(
        'Task',
        'doing',
        entity: const TicketProviderEntity.zentaoTask(execution: '31'),
      ),
    );

    await openMore(tester);
    await tester.tap(find.text('Clone task'));
    await tester.pumpAndSettle();

    final container = ProviderScope.containerOf(
      tester.element(find.byType(ZenTaoActions)),
    );
    expect(
      container.read(ticketEditorProvider),
      const NewTaskRoute(accountId: 'zt', executionId: '31', copyOf: '12'),
    );
  });

  testWidgets('a bug is sent to chat with its ref, title and link', (
    tester,
  ) async {
    final sent = <({String accountId, String title, String link})>[];
    await pump(
      tester,
      _ticket('Bug', 'active', url: 'https://zt.example/bug-view-12.html'),
      sendToChat:
          (
            context, {
            required accountId,
            required title,
            required link,
          }) async =>
              sent.add((accountId: accountId, title: title, link: link)),
    );

    await tester.tap(find.text('Send to chat'));
    await tester.pumpAndSettle();

    expect(sent, [
      (
        accountId: 'zt',
        title: '#12 t',
        link: 'https://zt.example/bug-view-12.html',
      ),
    ]);
  });

  testWidgets('no Send to chat without a link or a chat to send to', (
    tester,
  ) async {
    await pump(
      tester,
      _ticket('Task', 'doing', entity: const TicketProviderEntity.zentaoTask()),
      sendToChat:
          (
            context, {
            required accountId,
            required title,
            required link,
          }) async {},
    );
    expect(find.text('Send to chat'), findsNothing);

    await pump(
      tester,
      _ticket(
        'Task',
        'doing',
        entity: const TicketProviderEntity.zentaoTask(),
        url: 'https://zt.example/task-view-12.html',
      ),
    );
    expect(find.text('Send to chat'), findsNothing);
  });
}
