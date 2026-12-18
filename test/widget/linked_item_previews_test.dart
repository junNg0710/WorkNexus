import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:work_nexus/core/di/providers.dart';
import 'package:work_nexus/core/domain/adapters/merge_request_link_service.dart';
import 'package:work_nexus/core/domain/entities/provider_entity.dart';
import 'package:work_nexus/core/domain/entities/ticket.dart';
import 'package:work_nexus/core/domain/value_objects/linked_item_kind.dart';
import 'package:work_nexus/core/domain/value_objects/priority.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/domain/value_objects/unified_status.dart';
import 'package:work_nexus/core/error/failure.dart';
import 'package:work_nexus/core/error/result.dart';
import 'package:work_nexus/core/navigation/navigation_providers.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/core/tools/tool_registry_provider.dart';
import 'package:work_nexus/features/chat/presentation/providers/chat_group_providers.dart';
import 'package:work_nexus/features/chat/presentation/providers/chat_providers.dart';
import 'package:work_nexus/features/chat/presentation/providers/merge_request_providers.dart';
import 'package:work_nexus/features/chat/presentation/widgets/item_preview_card.dart';
import 'package:work_nexus/features/chat/presentation/widgets/merge_request_rows.dart';
import 'package:work_nexus/features/chat/presentation/widgets/ticket_preview_card.dart';
import 'package:work_nexus/l10n/app_localizations.dart';

class _MockService extends Mock implements MergeRequestLinkService {}

const _url = 'https://xddlabs.com/root/tbchat/-/merge_requests/3458';

const _mr = Ticket(
  id: 'gl:mr:99',
  accountId: 'gl',
  projectId: 'gl:root/tbchat',
  providerType: ProviderType.gitlab,
  externalKey: '3458',
  externalType: 'MergeRequest',
  title: 'Fix login token refresh',
  body: '',
  priority: Priority.medium,
  status: UnifiedStatus.done,
  providerStatus: 'merged',
  sourceHash: '',
  url: _url,
  providerEntity: TicketProviderEntity.gitlabItem(
    author: 'kan',
    sourceBranch: 'fix/token',
    additions: 1867,
    deletions: 106,
    changedFiles: 12,
  ),
);

const _issueUrl = 'https://xddlabs.com/root/tbchat_packages/-/issues/3';

const _issue = Ticket(
  id: 'gl:issue:7',
  accountId: 'gl',
  projectId: 'gl:root/tbchat_packages',
  providerType: ProviderType.gitlab,
  externalKey: '3',
  externalType: 'Issue',
  title: 'Package fails to build',
  body: '',
  priority: Priority.medium,
  status: UnifiedStatus.todo,
  providerStatus: 'opened',
  sourceHash: '',
  url: _issueUrl,
  providerEntity: TicketProviderEntity.gitlabItem(author: 'kan'),
);

void _answerFetchFor(_MockService service) => when(
  () => service.fetchMergeRequest(
    provider: any(named: 'provider'),
    kind: any(named: 'kind'),
    host: any(named: 'host'),
    project: any(named: 'project'),
    number: any(named: 'number'),
  ),
).thenAnswer((_) async => const Ok('gl:mr:99'));

void main() {
  late _MockService service;

  setUpAll(() {
    registerFallbackValue(ProviderType.gitlab);
    registerFallbackValue(LinkedItemKind.mergeRequest);
  });

  setUp(() => service = _MockService());

  Future<ProviderContainer> pump(
    WidgetTester tester, {
    required List<Ticket> tickets,
    String url = _url,
  }) async {
    final container = ProviderContainer(
      overrides: [
        mergeRequestLinkServiceProvider.overrideWithValue(service),
        ticketsProvider.overrideWith((ref) => Stream.value(tickets)),
        chatSelfAccountProvider.overrideWith((ref, id) => 'dyno'),
        chatUsersProvider.overrideWith((ref, id) => Stream.value(const {})),
        toolRegistryProvider.overrideWithValue(const {}),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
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
            body: url.contains('/issues/')
                ? ItemPreviewCard(url: url, accountId: 'a')
                : TicketPreviewCard(
                    url: url,
                    thread: (accountId: 'a', chatGid: 'c1'),
                  ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  testWidgets('shows the fetched state and opens it beside the chat', (
    tester,
  ) async {
    when(
      () => service.fetchMergeRequest(
        provider: any(named: 'provider'),
        kind: any(named: 'kind'),
        host: any(named: 'host'),
        project: any(named: 'project'),
        number: any(named: 'number'),
      ),
    ).thenAnswer((_) async => const Ok('gl:mr:99'));

    final container = await pump(tester, tickets: [_mr]);

    verify(
      () => service.fetchMergeRequest(
        provider: ProviderType.gitlab,
        kind: LinkedItemKind.mergeRequest,
        host: 'xddlabs.com',
        project: 'root/tbchat',
        number: '3458',
      ),
    ).called(1);
    expect(find.text('Fix login token refresh'), findsOneWidget);
    expect(find.text('MR !3458'), findsOneWidget);
    // The header names where it is; its size is said under the title.
    expect(find.text('root/tbchat'), findsOneWidget);
    expect(find.text('12 files'), findsOneWidget);
    expect(find.text('fix/token'), findsOneWidget);
    expect(find.text('+1867'), findsOneWidget);
    expect(find.byType(MergeRequestRows), findsOneWidget);
    expect(find.text('Merged'), findsOneWidget);
    expect(find.text('Opened by kan'), findsOneWidget);

    await tester.tap(find.text('MR !3458'));
    expect(container.read(openTicketIdProvider), 'gl:mr:99');
    // Ends the fetched state's freshness timer with the providers.
    await tester.pumpWidget(const SizedBox());
    container.dispose();
  });

  testWidgets('an issue shows where it is, its state and its author', (
    tester,
  ) async {
    when(
      () => service.fetchMergeRequest(
        provider: any(named: 'provider'),
        kind: any(named: 'kind'),
        host: any(named: 'host'),
        project: any(named: 'project'),
        number: any(named: 'number'),
      ),
    ).thenAnswer((_) async => const Ok('gl:issue:7'));

    final container = await pump(
      tester,
      tickets: [_issue],
      url: '$_issueUrl#note_1',
    );

    verify(
      () => service.fetchMergeRequest(
        provider: ProviderType.gitlab,
        kind: LinkedItemKind.issue,
        host: 'xddlabs.com',
        project: 'root/tbchat_packages',
        number: '3',
      ),
    ).called(1);
    expect(find.text('Package fails to build'), findsOneWidget);
    expect(find.text('Issue #3'), findsOneWidget);
    expect(find.text('root/tbchat_packages'), findsOneWidget);
    expect(find.text('Open, opened by kan'), findsOneWidget);

    await tester.tap(find.byType(ItemPreviewCard));
    expect(container.read(openTicketIdProvider), 'gl:issue:7');
    await tester.pumpWidget(const SizedBox());
    container.dispose();
  });

  testWidgets('without an account for the host it says so', (tester) async {
    when(
      () => service.fetchMergeRequest(
        provider: any(named: 'provider'),
        kind: any(named: 'kind'),
        host: any(named: 'host'),
        project: any(named: 'project'),
        number: any(named: 'number'),
      ),
    ).thenAnswer((_) async => const Err(NotFoundFailure('none')));

    final container = await pump(tester, tickets: const []);

    expect(
      find.textContaining(
        'Connect an account for xddlabs.com to see its status',
        findRichText: true,
      ),
      findsOneWidget,
    );
    expect(find.text('MR !3458'), findsOneWidget);
    expect(find.text('root/tbchat'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    container.dispose();
  });

  testWidgets('a merge request keeps the room of its branch and change '
      'rows while it loads', (tester) async {
    final fetched = Completer<Result<String>>();
    when(
      () => service.fetchMergeRequest(
        provider: any(named: 'provider'),
        kind: any(named: 'kind'),
        host: any(named: 'host'),
        project: any(named: 'project'),
        number: any(named: 'number'),
      ),
    ).thenAnswer((_) => fetched.future);
    final open = _mr.copyWith(
      providerStatus: 'opened',
      status: UnifiedStatus.review,
      providerEntity: const TicketProviderEntity.gitlabItem(
        author: 'kan',
        sourceBranch: 'fix/token',
        targetBranch: 'develop',
        additions: 18,
        deletions: 6,
        changedFiles: 3,
        approvedBy: ['lisa'],
        approvalsRequired: 2,
        approvalsLeft: 1,
      ),
    );
    var container = await pump(tester, tickets: const []);
    final loading = tester.getSize(find.byType(TicketPreviewCard)).height;
    expect(find.byType(MergeRequestRows), findsNothing);
    await tester.pumpWidget(const SizedBox());
    container.dispose();

    _answerFetchFor(service);
    container = await pump(tester, tickets: [open]);
    expect(find.text('1 of 2 approvals'), findsOneWidget);
    expect(
      loading,
      moreOrLessEquals(
        tester.getSize(find.byType(TicketPreviewCard)).height,
        epsilon: 8,
      ),
    );
    fetched.complete(const Ok('gl:mr:99'));
    await tester.pumpWidget(const SizedBox());
    container.dispose();
  });

  Future<void> leaveAndComeBack(WidgetTester tester) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
  }

  void answerFetch([String id = 'gl:mr:99']) => when(
    () => service.fetchMergeRequest(
      provider: any(named: 'provider'),
      kind: any(named: 'kind'),
      host: any(named: 'host'),
      project: any(named: 'project'),
      number: any(named: 'number'),
    ),
  ).thenAnswer((_) async => Ok(id));

  testWidgets('coming back to the app refetches an open MR', (tester) async {
    answerFetch();
    final open = _mr.copyWith(
      providerStatus: 'opened',
      status: UnifiedStatus.review,
    );
    final container = await pump(tester, tickets: [open]);

    await leaveAndComeBack(tester);

    verify(
      () => service.fetchMergeRequest(
        provider: any(named: 'provider'),
        kind: any(named: 'kind'),
        host: any(named: 'host'),
        project: any(named: 'project'),
        number: any(named: 'number'),
      ),
    ).called(2);
    await tester.pumpWidget(const SizedBox());
    container.dispose();
  });

  for (final (what, ticket) in [
    ('merged MR', _mr),
    ('closed issue', _issue.copyWith(providerStatus: 'closed')),
  ]) {
    testWidgets('a $what is not fetched again', (tester) async {
      answerFetch(ticket.id);
      final container = await pump(tester, tickets: [ticket], url: ticket.url!);

      await leaveAndComeBack(tester);

      verify(
        () => service.fetchMergeRequest(
          provider: any(named: 'provider'),
          kind: any(named: 'kind'),
          host: any(named: 'host'),
          project: any(named: 'project'),
          number: any(named: 'number'),
        ),
      ).called(1);
      await tester.pumpWidget(const SizedBox());
      container.dispose();
    });
  }
}
