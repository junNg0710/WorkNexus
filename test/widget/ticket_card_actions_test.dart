import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mocktail/mocktail.dart';
import 'package:work_nexus/core/domain/entities/provider_entity.dart';
import 'package:work_nexus/core/domain/entities/ticket.dart';
import 'package:work_nexus/core/domain/value_objects/priority.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/domain/value_objects/unified_status.dart';
import 'package:work_nexus/core/error/result.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/core/tools/tool_module.dart';
import 'package:work_nexus/core/tools/tool_registry_provider.dart';
import 'package:work_nexus/features/chat/presentation/providers/chat_controller.dart';
import 'package:work_nexus/features/chat/presentation/providers/chat_group_providers.dart';
import 'package:work_nexus/features/chat/presentation/providers/chat_providers.dart';
import 'package:work_nexus/features/chat/presentation/widgets/ticket_action_runner.dart';
import 'package:work_nexus/features/chat/presentation/widgets/ticket_card_footer.dart';
import 'package:work_nexus/l10n/app_localizations.dart';
import 'package:work_nexus/l10n/app_localizations_en.dart';
import 'package:work_nexus/tools/gitlab/presentation/detail/gitlab_card_actions.dart';
import 'package:work_nexus/tools/zentao/presentation/detail/zentao_card_actions.dart';

class _MockController extends Mock implements ChatController {}

Ticket _ticket({
  ProviderType provider = ProviderType.zentao,
  String type = 'Bug',
  String status = 'active',
  TicketProviderEntity? entity,
}) => Ticket(
  id: 'acc:1',
  accountId: 'acc',
  projectId: 'acc:p',
  providerType: provider,
  externalKey: '1',
  externalType: type,
  title: 'App treo',
  body: '',
  priority: Priority.medium,
  status: UnifiedStatus.todo,
  providerStatus: status,
  sourceHash: '',
  providerEntity: entity,
);

/// A tool offering [action] on every ticket.
class _Module extends ToolModule {
  const _Module(this.action);

  final ToolTicketAction action;

  @override
  ProviderType get providerType => ProviderType.zentao;

  @override
  SectionId get defaultSection => const SectionId('bugs');

  @override
  List<ToolTicketAction> ticketActions(AppL10n l, Ticket ticket) => [action];
}

void main() {
  final l = AppL10nEn();
  List<String> labels(List<ToolTicketAction> actions) => [
    for (final a in actions) a.label,
  ];

  group('what a card offers', () {
    test('a ZenTao ticket: what its state allows, the next step first', () {
      final bug = zenTaoCardActions(l, _ticket());
      expect(labels(bug), ['Resolve']);
      expect(bug.single.primary, isTrue);

      final task = zenTaoCardActions(l, _ticket(type: 'Task', status: 'doing'));
      expect(task.where((a) => a.primary), hasLength(1));
      expect(task.where((a) => a.destructive), hasLength(1));

      expect(zenTaoCardActions(l, _ticket(type: 'Story')), isEmpty);
    });

    test('a merge request: approval, while it is up to the user', () {
      List<String> of({
        String type = 'MergeRequest',
        String status = 'opened',
        bool? approved,
        bool? may,
      }) => labels(
        gitLabCardActions(
          l,
          _ticket(
            provider: ProviderType.gitlab,
            type: type,
            status: status,
            entity: TicketProviderEntity.gitlabItem(
              userHasApproved: approved,
              userCanApprove: may,
            ),
          ),
        ),
      );
      expect(of(), ['Approve']);
      expect(of(approved: true), isEmpty);
      expect(of(may: false), isEmpty);
      expect(of(status: 'merged'), isEmpty);
      expect(of(type: 'Issue'), isEmpty);
    });
  });

  testWidgets('a double click on the main action does it once', (tester) async {
    const thread = (accountId: 'acc', chatGid: 'g1');
    final running = Completer<bool>();
    var runs = 0;
    final action = ToolTicketAction(
      label: 'Approve',
      icon: LucideIcons.check300,
      primary: true,
      run: (context, {extra}) {
        runs++;
        return running.future;
      },
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          chatControllerProvider.overrideWithValue(_MockController()),
          chatCanSendProvider(thread).overrideWithValue(true),
          chatSelfAccountProvider.overrideWith((ref, id) => null),
          chatUsersProvider.overrideWith((ref, id) => Stream.value(const {})),
          toolRegistryProvider.overrideWithValue({
            ProviderType.zentao: _Module(action),
          }),
        ],
        child: MaterialApp(
          localizationsDelegates: AppL10n.localizationsDelegates,
          supportedLocales: AppL10n.supportedLocales,
          theme: buildAppTheme(
            variant: AppThemeVariant.light,
            surface: SurfaceStyle.outline,
            density: AppDensity.comfortable,
          ),
          home: Scaffold(
            body: TicketCardFooter(
              ticket: _ticket(),
              reference: '#1',
              thread: thread,
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Approve'));
    await tester.pump();
    await tester.tap(find.text('Approve'), warnIfMissed: false);
    await tester.pump();
    expect(runs, 1);

    running.complete(false);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Approve'));
    expect(runs, 2, reason: 'it can be tried again');
  });

  group('telling the chat', () {
    const thread = (accountId: 'acc', chatGid: 'g1');
    late _MockController chat;

    setUp(() {
      chat = _MockController();
      when(
        () => chat.send(any(), any(), any()),
      ).thenAnswer((_) async => const Ok(null));
    });

    /// Runs an action whose form is [AlertDialog] with the caller's question
    /// and a button that answers [done].
    Future<void> run(
      WidgetTester tester, {
      required bool done,
      required bool tell,
      bool canSend = true,
    }) async {
      final action = ToolTicketAction(
        label: 'Resolve',
        icon: LucideIcons.check300,
        run: (context, {extra}) async =>
            await showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
                content: extra,
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, done),
                    child: const Text('Done'),
                  ),
                ],
              ),
            ) ??
            false,
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            chatControllerProvider.overrideWithValue(chat),
            chatCanSendProvider(thread).overrideWithValue(canSend),
          ],
          child: MaterialApp(
            localizationsDelegates: AppL10n.localizationsDelegates,
            supportedLocales: AppL10n.supportedLocales,
            theme: buildAppTheme(
              variant: AppThemeVariant.light,
              surface: SurfaceStyle.outline,
              density: AppDensity.comfortable,
            ),
            home: Scaffold(
              body: Consumer(
                builder: (context, ref, _) => TextButton(
                  onPressed: () => runTicketActionFromChat(
                    context,
                    ref,
                    action: action,
                    ticket: _ticket(),
                    reference: '#1',
                    thread: thread,
                  ),
                  child: const Text('Run'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Run'));
      await tester.pumpAndSettle();
      if (tell) {
        await tester.tap(find.text(l.chatTicketPostUpdate));
        await tester.pump();
      }
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
    }

    testWidgets('posts once it is done, when asked to', (tester) async {
      await run(tester, done: true, tell: true);
      verify(
        () => chat.send(
          'acc',
          'g1',
          l.chatTicketPosted('Resolve', '#1', 'App treo'),
        ),
      ).called(1);
    });

    testWidgets('says nothing unasked, or when it was not done', (
      tester,
    ) async {
      await run(tester, done: true, tell: false);
      await run(tester, done: false, tell: true);
      verifyNever(() => chat.send(any(), any(), any()));
    });

    testWidgets('does not offer to in a chat one can only read', (
      tester,
    ) async {
      await run(tester, done: true, tell: false, canSend: false);
      expect(find.text(l.chatTicketPostUpdate), findsNothing);
    });
  });
}
