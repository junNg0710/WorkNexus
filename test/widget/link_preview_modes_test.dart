import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/database/database.dart';
import 'package:work_nexus/core/domain/entities/ci_job.dart';
import 'package:work_nexus/core/domain/entities/ci_job_leg.dart';
import 'package:work_nexus/core/domain/entities/provider_entity.dart';
import 'package:work_nexus/core/domain/entities/ticket.dart';
import 'package:work_nexus/core/domain/value_objects/ci_job_state.dart';
import 'package:work_nexus/core/domain/value_objects/priority.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/domain/value_objects/unified_status.dart';
import 'package:work_nexus/core/error/result.dart';
import 'package:work_nexus/core/navigation/navigation_providers.dart';
import 'package:work_nexus/core/settings/app_settings.dart';
import 'package:work_nexus/core/settings/link_preview_mode.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/core/tools/ci_jobs.dart';
import 'package:work_nexus/core/util/labels.dart';
import 'package:work_nexus/features/chat/domain/entities/chat_message.dart';
import 'package:work_nexus/features/chat/domain/entities/chat_user.dart';
import 'package:work_nexus/features/chat/domain/entities/link_preview.dart';
import 'package:work_nexus/features/chat/domain/value_objects/message_content.dart';
import 'package:work_nexus/features/chat/presentation/providers/chat_group_providers.dart';
import 'package:work_nexus/features/chat/presentation/providers/chat_providers.dart';
import 'package:work_nexus/features/chat/presentation/providers/chat_work_providers.dart';
import 'package:work_nexus/features/chat/presentation/widgets/ci_job_card.dart';
import 'package:work_nexus/features/chat/presentation/widgets/link_preview_card.dart';
import 'package:work_nexus/features/chat/presentation/widgets/message_bubble.dart';
import 'package:work_nexus/features/chat/presentation/widgets/message_previews.dart';
import 'package:work_nexus/features/chat/presentation/widgets/mini_preview_facts.dart';
import 'package:work_nexus/features/chat/presentation/widgets/mini_previews.dart';
import 'package:work_nexus/features/chat/presentation/widgets/ticket_preview_card.dart';
import 'package:work_nexus/l10n/app_localizations.dart';

import '../support/di_test_harness.dart';

const _users = {
  1: ChatUser(accountId: 'a', userId: 1, account: 'dyno', realname: 'Dyno'),
  2: ChatUser(accountId: 'a', userId: 2, account: 'lisa', realname: 'Lisa'),
};

String _bug(int id) => 'https://zt.example.com/zentao/bug-view-$id.html';
const _task = 'https://zt.example.com/zentao/task-view-3.html';
const _mr = 'https://gitlab.example.com/sample/app/-/merge_requests/12';
const _job = 'https://ci.example.com/#/jobs/j-472';
const _page = 'https://docs.example.com/guide';
const _video = 'https://youtu.be/sample-01';

Ticket _ticket(String url) {
  if (url == _mr) {
    return const Ticket(
      id: 'gl:mr:12',
      accountId: 'gl',
      projectId: 'gl:sample/app',
      providerType: ProviderType.gitlab,
      externalKey: '12',
      title: 'Stop the viewer leaking',
      body: '',
      priority: Priority.medium,
      status: UnifiedStatus.todo,
      providerStatus: 'opened',
      sourceHash: '',
      providerEntity: TicketProviderEntity.gitlabItem(
        sourceBranch: 'fix/viewer-leak',
        targetBranch: 'develop',
        changedFiles: 4,
        additions: 128,
        deletions: 37,
        approvedBy: ['a'],
        approvalsRequired: 2,
        approvalsLeft: 1,
      ),
    );
  }
  final link = RegExp(r'(\w+)-view-(\d+)').firstMatch(url)!;
  final id = link[2]!;
  return Ticket(
    id: 'acc:$id',
    accountId: 'acc',
    projectId: 'acc:p',
    providerType: ProviderType.zentao,
    externalKey: id,
    externalType: link[1]!,
    title: 'Sample ticket $id',
    body: '',
    priority: Priority.high,
    status: UnifiedStatus.todo,
    providerStatus: 'active',
    sourceHash: '',
    assignee: 'lisa',
    providerEntity: link[1] == 'bug'
        ? const TicketProviderEntity.zentaoBug(severity: 2)
        : const TicketProviderEntity.zentaoTask(left: 2),
  );
}

/// One running build, read at once; counts nothing.
class _Jobs implements CiJobs {
  late final _preview = Provider.family<CiJobPreview, String>(
    (ref, url) => (
      known: true,
      job: CiJob(
        id: 'j-472',
        number: 472,
        action: 'Build the app',
        state: CiJobState.running,
        branch: 'feat/sample-branch',
        startedBy: 'Sample Person',
        createdAt: DateTime.now().subtract(const Duration(hours: 3)),
        legs: [
          CiJobLeg(
            platform: 'android',
            state: CiJobState.succeeded,
            startedAt: DateTime(2026, 12, 18, 1),
            finishedAt: DateTime(2026, 12, 18, 1, 14),
          ),
          const CiJobLeg(platform: 'ios', state: CiJobState.running),
        ],
      ),
    ),
  );

  @override
  ProviderListenable<CiJobPreview> preview(String url) => _preview(url);

  @override
  ProviderListenable<String?> lanOrigin(String url) => Provider((ref) => null);

  @override
  ProviderListenable<String?> origin(String url) =>
      Provider((ref) => 'https://ci.example.com');

  @override
  Future<Result<void>> run(String url, CiJobCommand command) async =>
      const Ok(null);
}

void main() {
  late AppDatabase db;
  late List<String> tickets;
  late List<String> pages;

  setUp(() async {
    db = await setUpTestLocator();
    tickets = [];
    pages = [];
  });
  tearDown(() async => resetTestLocator(db));

  Future<void> pump(
    WidgetTester tester,
    String text, {
    LinkPreviewMode? mode,
    bool picture = true,
    double textScale = 1,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          initialAppSettingsProvider.overrideWithValue(
            mode == null
                ? const AppSettings()
                : AppSettings(chatLinkPreviews: mode),
          ),
          chatLinkedTicketProvider.overrideWith((ref, url) {
            tickets.add(url);
            return (ticket: _ticket(url), loading: false, failure: null);
          }),
          chatLinkPreviewProvider.overrideWith((ref, url) async {
            pages.add(url);
            return url == _video
                ? const LinkPreview(
                    url: _video,
                    title: 'Opening the app faster',
                    description: 'Sample Channel',
                    imageUrl: 'https://img.example.com/v.jpg',
                  )
                : LinkPreview(
                    url: url,
                    title: 'A sample guide',
                    description: 'How the sample works',
                    imageUrl: picture ? 'https://img.example.com/a.png' : null,
                  );
          }),
          ciJobsProvider.overrideWithValue(_Jobs()),
          chatSelfAccountProvider.overrideWith((ref, id) => 'dyno'),
          chatUsersProvider.overrideWith((ref, id) => Stream.value(_users)),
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
          // The test font draws every letter a square as wide as it is
          // tall: smaller, a row's facts fit as they do in the app's font.
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: Scaffold(
            body: SingleChildScrollView(
              child: SizedBox(
                width: 780,
                child: MessageBubble(
                  chat: (accountId: 'a', chatGid: 'c1'),
                  message: ChatMessage(
                    accountId: 'a',
                    gid: 'g1',
                    chatGid: 'c1',
                    serverId: 7,
                    senderId: 1,
                    sentAt: DateTime(2026, 12, 18, 9),
                    content: MessageContent.text(text),
                    isMine: false,
                  ),
                  users: _users,
                  onOpenThread: (_) {},
                  onReply: (_) {},
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  Finder inMini(Finder of) =>
      find.descendant(of: find.byType(MiniPreviews), matching: of);

  testWidgets('Full is the default: the cards', (tester) async {
    expect(const AppSettings().chatLinkPreviews, LinkPreviewMode.full);
    await pump(tester, 'see ${_bug(2)} $_job $_page');
    expect(find.byType(TicketPreviewCard), findsOneWidget);
    expect(find.byType(CiJobCard), findsOneWidget);
    expect(find.byType(LinkPreviewCard), findsOneWidget);
    expect(find.byType(MiniPreviews), findsNothing);
    await disposeTree(tester);
  });

  testWidgets('Off: the links stay text, nothing under them, nothing read', (
    tester,
  ) async {
    await pump(
      tester,
      'see ${_bug(2)} $_mr $_job $_page',
      mode: LinkPreviewMode.off,
    );
    expect(find.byType(MessagePreviews), findsNothing);
    expect(find.textContaining(_page), findsOneWidget);
    expect(pages, isEmpty, reason: 'no page is read while Off');
    expect(tickets, isEmpty);
    await disposeTree(tester);
  });

  testWidgets('Minimal: one frame, a row for each kind of link', (
    tester,
  ) async {
    final p = priorityCode(Priority.high);
    await pump(
      tester,
      'see ${_bug(2)} $_task $_mr $_job $_page',
      mode: LinkPreviewMode.minimal,
      textScale: 0.6,
    );
    expect(find.byType(MiniPreviews), findsOneWidget);
    expect(find.byType(TicketPreviewCard), findsNothing);
    for (final text in [
      // A bug: its levels, person; a task: the same and its hours.
      'Bug #2', 'Sample ticket 2', 'S2', p,
      'Task #3', 'Sample ticket 3', '0h logged, 2h left',
      // A merge request: branches, size, approvals.
      'MR !12', 'Stop the viewer leaking', 'fix/viewer-leak \u2192 develop',
      '4 files', '+128', '\u221237', '1 of 2 approvals',
      // A build: its branch as the title, each platform, who and when.
      'Build #472', 'feat/sample-branch', 'Running', 'Android 14 min',
      'iOS running', 'Sample Person, 3h ago',
      // A page with a picture: its title, then the site and description.
      'A sample guide', 'docs.example.com', 'How the sample works',
    ]) {
      expect(inMini(find.text(text)), findsWidgets, reason: text);
    }
    // Who has the bug and the task, by the name the chat knows, as the
    // card says it.
    expect(inMini(find.text('Assigned to Lisa')), findsNWidgets(2));
    expect(tester.takeException(), isNull);
    await disposeTree(tester);
  });

  testWidgets('Minimal: a page without a picture has its site before the '
      'title; a video, YouTube and the channel', (tester) async {
    await pump(
      tester,
      'see $_page',
      mode: LinkPreviewMode.minimal,
      picture: false,
    );
    for (final text in ['D', 'docs.example.com', 'A sample guide']) {
      expect(inMini(find.text(text)), findsOneWidget, reason: text);
    }
    await disposeTree(tester);

    await pump(tester, 'watch $_video', mode: LinkPreviewMode.minimal);
    for (final text in [
      'Opening the app faster',
      'youtube.com',
      'Sample Channel',
    ]) {
      expect(inMini(find.text(text)), findsOneWidget, reason: text);
    }
    await disposeTree(tester);
  });

  testWidgets('Minimal: several tickets, the first four until asked', (
    tester,
  ) async {
    await pump(
      tester,
      [for (var id = 2; id <= 7; id++) _bug(id)].join(' '),
      mode: LinkPreviewMode.minimal,
    );
    expect(inMini(find.textContaining('Bug #')), findsNWidgets(4));
    await tester.tap(find.text('Show 2 more'));
    await tester.pump();
    expect(inMini(find.textContaining('Bug #')), findsNWidgets(6));
    await disposeTree(tester);
  });

  testWidgets('Minimal: a tap on a row opens what the card opens', (
    tester,
  ) async {
    await pump(tester, 'see ${_bug(2)}', mode: LinkPreviewMode.minimal);
    await tester.tap(find.text('Sample ticket 2'));
    final scope = ProviderScope.containerOf(
      tester.element(find.byType(MiniPreviews)),
    );
    expect(scope.read(appNavProvider).openTicketId, 'acc:2');
    await disposeTree(tester);
  });

  testWidgets('a narrow row: the long facts give way, the short ones stay '
      'whole', (tester) async {
    const style = TextStyle(fontSize: 12);
    final facts = [
      miniFact('S1'),
      miniFact('P1'),
      miniFact('A long module name', shrinks: true),
      miniFact('Due today'),
    ];
    for (final width in [260.0, 200.0]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(
            variant: AppThemeVariant.light,
            surface: SurfaceStyle.outline,
            density: AppDensity.comfortable,
          ),
          home: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: width,
              height: 20,
              child: MiniPreviewFacts(facts: facts, style: style),
            ),
          ),
        ),
      );
      double shown(String text) => tester.getSize(find.text(text)).width;
      // The test font: each letter as wide as the font is tall.
      for (final short in ['S1', 'P1', 'Due today']) {
        expect(shown(short), short.length * 12.0, reason: '$short at $width');
      }
      final module = find.text('A long module name');
      if (width == 260) {
        expect(tester.getSize(module).width, lessThan(18 * 12));
      } else {
        expect(module, findsNothing, reason: 'too little left of it');
      }
      expect(tester.takeException(), isNull);
    }
  });
}
