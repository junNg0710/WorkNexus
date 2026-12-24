import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:work_nexus/core/error/failure.dart';
import 'package:work_nexus/core/error/result.dart';
import 'package:work_nexus/core/settings/app_settings.dart';
import 'package:work_nexus/core/settings/chat_privacy.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/features/chat/domain/entities/chat_conversation.dart';
import 'package:work_nexus/features/chat/domain/entities/chat_message.dart';
import 'package:work_nexus/features/chat/domain/entities/chat_user.dart';
import 'package:work_nexus/features/chat/domain/repositories/chat_repository.dart';
import 'package:work_nexus/features/chat/domain/value_objects/chat_search_period.dart';
import 'package:work_nexus/features/chat/domain/value_objects/chat_timeline_extent.dart';
import 'package:work_nexus/features/chat/domain/value_objects/message_content.dart';
import 'package:work_nexus/features/chat/presentation/providers/chat_providers.dart';
import 'package:work_nexus/features/chat/presentation/providers/chat_search_providers.dart';
import 'package:work_nexus/features/chat/presentation/widgets/chat_layout.dart';
import 'package:work_nexus/features/chat/presentation/widgets/chat_search_keeper.dart';
import 'package:work_nexus/features/chat/presentation/widgets/chat_search_panel.dart';
import 'package:work_nexus/features/chat/presentation/widgets/chat_search_result_row.dart';
import 'package:work_nexus/features/chat/presentation/widgets/chat_search_strip.dart';
import 'package:work_nexus/l10n/app_localizations.dart';

class _Repo extends Mock implements ChatRepository {}

const _thread = (accountId: 'acc1', chatGid: 'g1');

const _users = {
  101: ChatUser(
    accountId: 'acc1',
    userId: 101,
    account: 'edward_smith',
    realname: 'Edward Smith',
  ),
  102: ChatUser(
    accountId: 'acc1',
    userId: 102,
    account: 'oliver_brown',
    realname: 'Oliver Brown',
  ),
};

/// A search as a chat has it: the results while they show, else the strip.
class _Search extends ConsumerWidget {
  const _Search();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final search = ref.watch(chatThreadSearchProvider(_thread));
    return Column(
      children: [
        if (search.isOpen) const ChatSearchKeeper(thread: _thread),
        if (search.isOpen && !search.showsList)
          const ChatSearchStrip(thread: _thread),
        if (search.showsList)
          const Expanded(
            child: ChatSearchPanel(thread: _thread, users: _users),
          ),
      ],
    );
  }
}

void main() {
  const thread = _thread;

  final sampleMessages = <ChatMessage>[
    ChatMessage(
      accountId: 'acc1',
      gid: 'msg-1',
      chatGid: 'g1',
      senderId: 101,
      sentAt: DateTime(2026, 10, 13, 10, 30),
      content: const MessageContent.text(
        'Please check the latest documentation release',
      ),
      isMine: false,
      serverId: 1001,
      index: 1,
    ),
    ChatMessage(
      accountId: 'acc1',
      gid: 'msg-2',
      chatGid: 'g1',
      senderId: 102,
      sentAt: DateTime(2026, 10, 13, 11),
      content: const MessageContent.text(
        'Documentation was reviewed by Oliver and approved',
      ),
      isMine: false,
      serverId: 1002,
      index: 2,
    ),
  ];

  Widget buildSearchHarness({
    List<ChatMessage> matches = const [],
    Future<ChatSearchResults> Function(Ref ref)? threadMatches,
    ChatRepository? repository,
    VoidCallback? onSearch,
    ChatSearchPeriod period = ChatSearchPeriod.all,
    bool room = true,
    String locale = 'en',
  }) {
    return ProviderScope(
      overrides: [
        if (repository != null)
          chatRepositoryProvider.overrideWithValue(repository),
        chatSearchPeriodProvider('acc1').overrideWith((ref) => period),
        chatThreadSearchMatchesProvider(thread).overrideWith(
          threadMatches ??
              (ref) async {
                onSearch?.call();
                return (messages: matches, hasMore: false);
              },
        ),
        chatConversationsProvider('acc1').overrideWith(
          (ref) => Stream.value([
            ChatConversation(
              accountId: 'acc1',
              gid: 'g1',
              type: ChatType.group,
              name: 'General Discussion',
              lastActiveAt: DateTime.now(),
            ),
          ]),
        ),
        chatUsersProvider('acc1').overrideWith((ref) => Stream.value(_users)),
      ],
      child: MaterialApp(
        localizationsDelegates: AppL10n.localizationsDelegates,
        supportedLocales: AppL10n.supportedLocales,
        locale: Locale(locale),
        theme: buildAppTheme(
          variant: AppThemeVariant.light,
          surface: SurfaceStyle.outline,
          density: AppDensity.comfortable,
        ),
        home: Scaffold(
          body: ChatLayoutScope(
            layout: ChatLayout(compactList: false, infoRoom: room),
            child: const _Search(),
          ),
        ),
      ),
    );
  }

  ProviderContainer containerOf(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(_Search)));

  /// Starts a search and types [query].
  Future<void> search(WidgetTester tester, String query) async {
    containerOf(tester).read(chatThreadSearchProvider(thread).notifier).open();
    await tester.pump();
    await tester.enterText(find.byType(TextField), query);
  }

  int? jumpedTo(WidgetTester tester) =>
      containerOf(tester).read(chatJumpRequestProvider(thread));

  ChatMessage picked(WidgetTester tester) => tester
      .widgetList<ChatSearchResultRow>(find.byType(ChatSearchResultRow))
      .singleWhere((row) => row.picked)
      .message;

  /// The marked parts of the text of the results.
  List<String> marked(WidgetTester tester) {
    final out = <String>[];
    for (final text in tester.widgetList<RichText>(
      find.descendant(
        of: find.byType(ChatSearchResultRow),
        matching: find.byType(RichText),
      ),
    )) {
      text.text.visitChildren((span) {
        if (span is TextSpan && span.style?.backgroundColor != null) {
          out.add(span.text!);
        }
        return true;
      });
    }
    return out;
  }

  List<ChatMessage> many(int count) => [
    for (var i = count; i > 0; i--)
      sampleMessages.first.copyWith(
        gid: 'many-$i',
        serverId: i,
        index: i,
        sentAt: DateTime(2026, 10, 1 + i ~/ 10, 9, i % 60),
        content: MessageContent.text('doc number $i ${'and more ' * (i % 9)}'),
      ),
  ];

  testWidgets('typing lists every message found, newest first under its day, '
      'and leaves the chat where it is', (tester) async {
    await tester.pumpWidget(
      buildSearchHarness(
        matches: [
          ...sampleMessages.reversed,
          sampleMessages.first.copyWith(
            gid: 'msg-0',
            sentAt: DateTime(2026, 10, 12),
          ),
        ],
      ),
    );
    containerOf(tester).read(chatThreadSearchProvider(thread).notifier).open();
    await tester.pumpAndSettle();
    expect(find.text('Search this chat'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'DOCUMENTATION');
    await tester.pumpAndSettle();
    expect(find.text('3 results'), findsOneWidget);
    expect(find.byType(ChatSearchResultRow), findsNWidgets(3));
    expect(find.text('October 13'), findsOneWidget);
    expect(find.text('October 12'), findsOneWidget);
    expect(marked(tester), ['Documentation', 'documentation', 'documentation']);
    expect(find.text('No more results'), findsOneWidget);
    expect(jumpedTo(tester), isNull);
  });

  testWidgets('a click goes to a message; keys step to older and newer ones '
      'from there, around the ends', (tester) async {
    await tester.pumpWidget(
      buildSearchHarness(matches: sampleMessages.reversed.toList()),
    );
    await search(tester, 'doc');
    await tester.pumpAndSettle();

    await tester.tap(find.byType(ChatSearchResultRow).last);
    await tester.pumpAndSettle();
    expect(picked(tester).gid, 'msg-1');
    expect(jumpedTo(tester), 1001);
    expect(find.text('2 of 2'), findsOneWidget);

    for (final (key, shift, gid) in [
      (LogicalKeyboardKey.enter, false, 'msg-2'),
      (LogicalKeyboardKey.arrowDown, false, 'msg-1'),
      (LogicalKeyboardKey.arrowUp, false, 'msg-2'),
      (LogicalKeyboardKey.enter, true, 'msg-1'),
    ]) {
      if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shift);
      await tester.sendKeyEvent(key);
      if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shift);
      await tester.pumpAndSettle();
      expect(picked(tester).gid, gid, reason: '$key');
      expect(jumpedTo(tester), picked(tester).serverId);
    }
  });

  testWidgets('the first step is to the newest message found, or with Shift '
      'the oldest', (tester) async {
    for (final (shift, gid) in [(false, 'msg-2'), (true, 'msg-1')]) {
      await tester.pumpWidget(
        buildSearchHarness(matches: sampleMessages.reversed.toList()),
      );
      await search(tester, 'doc');
      await tester.pumpAndSettle();
      if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shift);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shift);
      await tester.pumpAndSettle();
      expect(picked(tester).gid, gid);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('keys are left to an input method putting a word together', (
    tester,
  ) async {
    await tester.pumpWidget(buildSearchHarness(matches: sampleMessages));
    await search(tester, 'doc');
    await tester.pumpAndSettle();
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: 'doc',
        selection: TextSelection.collapsed(offset: 3),
        composing: TextRange(start: 0, end: 3),
      ),
    );
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(jumpedTo(tester), isNull);
  });

  testWidgets('Esc, also with words typed, and the button end the search', (
    tester,
  ) async {
    for (final close in [
      () => tester.sendKeyEvent(LogicalKeyboardKey.escape),
      () => tester.tap(find.byTooltip('Close search (Esc)')),
    ]) {
      await tester.pumpWidget(buildSearchHarness(matches: sampleMessages));
      await search(tester, 'doc');
      await tester.pumpAndSettle();
      await close();
      await tester.pumpAndSettle();
      expect(find.byType(ChatSearchPanel), findsNothing);
      expect(
        containerOf(tester).read(chatThreadSearchProvider(thread)),
        const ChatThreadSearch(),
      );
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('more results are loaded on request, and by stepping past the '
      'last', (tester) async {
    final all = many(chatSearchPageSize + 5);
    await tester.pumpWidget(
      buildSearchHarness(
        threadMatches: (ref) async {
          final limit = ref.watch(
            chatThreadSearchProvider(thread).select((s) => s.limit),
          );
          return (
            messages: all.take(limit).toList(),
            hasMore: all.length > limit,
          );
        },
      ),
    );
    await search(tester, 'doc');
    await tester.pumpAndSettle();
    expect(find.text('100+ results'), findsOneWidget);

    // Around the newest end to the oldest loaded, far down the list.
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    expect(find.text('100 of 100+'), findsOneWidget);
    expect(picked(tester).gid, 'many-6');
    final list = tester.getRect(find.byType(CustomScrollView));
    final row = find.byWidgetPredicate(
      (w) => w is ChatSearchResultRow && w.picked,
    );
    expect(list.contains(tester.getRect(row).topLeft), isTrue);
    expect(tester.getRect(row).bottom, lessThanOrEqualTo(list.bottom));

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(find.text('101 of 105'), findsOneWidget);
    expect(picked(tester).gid, 'many-5');

    await tester.enterText(find.byType(TextField), 'number');
    await tester.pumpAndSettle();
    expect(find.text('100+ results'), findsOneWidget, reason: 'a page again');
    await tester.dragUntilVisible(
      find.text('Load more'),
      find.byType(CustomScrollView),
      const Offset(0, -600),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Load more'));
    await tester.pumpAndSettle();
    expect(find.text('105 results'), findsOneWidget);
    expect(find.text('Load more'), findsNothing);
  });

  testWidgets('over the chat, the results make way for the message gone to '
      'and come back on it', (tester) async {
    await tester.pumpWidget(buildSearchHarness(matches: many(80), room: false));
    await search(tester, 'doc');
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(
      find.textContaining('doc number 30', findRichText: true),
      find.byType(CustomScrollView),
      const Offset(0, -300),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('doc number 30', findRichText: true));
    await tester.pumpAndSettle();
    expect(find.byType(ChatSearchPanel), findsNothing);
    expect(jumpedTo(tester), 30);
    expect(find.text('“doc”'), findsOneWidget);
    expect(find.text('51 of 80'), findsOneWidget);

    // Enter on a button presses it.
    final newer = find.byTooltip('Newer result (Shift+Enter)');
    Focus.of(
      tester.element(find.descendant(of: newer, matching: find.byType(Icon))),
    ).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(jumpedTo(tester), 31);
    await tester.tap(find.byTooltip('Older result (Enter)'));
    await tester.pumpAndSettle();
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.tap(find.text('Results'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('doc number 30', findRichText: true));
    await tester.pumpAndSettle();

    // Buttons and keys go on stepping.
    await tester.tap(find.byTooltip('Older result (Enter)'));
    await tester.pumpAndSettle();
    expect(jumpedTo(tester), 29);
    await tester.tap(find.byTooltip('Newer result (Shift+Enter)'));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('52 of 80'), findsOneWidget);

    await tester.tap(find.text('Results'));
    await tester.pumpAndSettle();
    expect(find.byType(ChatSearchStrip), findsNothing);
    final row = find.byWidgetPredicate(
      (w) => w is ChatSearchResultRow && w.picked,
    );
    expect(picked(tester).gid, 'many-29');
    final list = tester.getRect(find.byType(CustomScrollView));
    expect(tester.getRect(row).top, greaterThanOrEqualTo(list.top));
    expect(tester.getRect(row).bottom, lessThanOrEqualTo(list.bottom));
    expect(find.text('doc'), findsOneWidget, reason: 'the words typed');
  });

  testWidgets('a match out of sight in the message still shows in its row', (
    tester,
  ) async {
    ChatMessage saying(String gid, String text, {bool markdown = false}) =>
        sampleMessages.first.copyWith(
          gid: gid,
          content: MessageContent.text(text, markdown: markdown),
        );
    await tester.pumpWidget(
      buildSearchHarness(
        matches: [
          saying('far', '${'some words ' * 30}then Needle and more'),
          saying('url', 'see https://zt.example.com/needle-view.html'),
          saying('code', '```\nvar needle = 1;\n```', markdown: true),
          saying('none', 'found by the store, not here'),
        ],
      ),
    );
    await search(tester, 'needle');
    await tester.pumpAndSettle();
    expect(find.byType(ChatSearchResultRow), findsNWidgets(4));
    expect(marked(tester), ['Needle', 'needle', 'needle']);
    expect(
      find.textContaining(
        RegExp('^….*then Needle and more'),
        findRichText: true,
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('the time range is picked for every search of the account, and '
      'offered to be dropped when nothing is found in it', (tester) async {
    await tester.pumpWidget(buildSearchHarness());
    await search(tester, 'doc');
    await tester.pumpAndSettle();
    expect(find.text('No results for “doc”'), findsOneWidget);
    expect(find.text('Search any time'), findsNothing);

    await tester.tap(find.text('Any time'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Past 7 days'));
    await tester.pumpAndSettle();
    final period = chatSearchPeriodProvider('acc1');
    expect(containerOf(tester).read(period), ChatSearchPeriod.week);

    await tester.tap(find.text('Search any time'));
    await tester.pumpAndSettle();
    expect(containerOf(tester).read(period), ChatSearchPeriod.all);
  });

  testWidgets('a search that fails after one that did not keeps nothing of '
      'it', (tester) async {
    await tester.pumpWidget(
      buildSearchHarness(
        threadMatches: (ref) async {
          final query = ref.watch(
            chatThreadSearchProvider(thread).select((s) => s.query),
          );
          if (query == 'bad') throw const StorageFailure('disk');
          return (messages: sampleMessages, hasMore: false);
        },
      ),
    );
    await search(tester, 'doc');
    await tester.pumpAndSettle();
    expect(find.byType(ChatSearchResultRow), findsNWidgets(2));

    await tester.enterText(find.byType(TextField), 'bad');
    await tester.pumpAndSettle();
    expect(find.byType(ChatSearchResultRow), findsNothing);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('the privacy mode hides who wrote a result and what, but for '
      'the one pointed at', (tester) async {
    await tester.pumpWidget(buildSearchHarness(matches: sampleMessages));
    containerOf(tester)
        .read(appSettingsProvider.notifier)
        .setChatPrivacy(const ChatPrivacy(enabled: true));
    await search(tester, 'doc');
    await tester.pumpAndSettle();

    final rows = find.byType(ChatSearchResultRow);
    double shown(int row) => tester
        .widget<AnimatedOpacity>(
          find.descendant(
            of: rows.at(row),
            matching: find.byType(AnimatedOpacity),
          ),
        )
        .opacity;
    expect(find.text('Edward Smith'), findsNothing);
    expect(find.text('Oliver Brown'), findsNothing);
    expect([shown(0), shown(1)], everyElement(lessThan(0.2)));

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(rows.first));
    await tester.pumpAndSettle();
    expect(find.text('Edward Smith'), findsOneWidget);
    expect(find.text('Oliver Brown'), findsNothing);
    expect(shown(0), 1);
    expect(shown(1), lessThan(0.2));
  });

  testWidgets('a failed search says so rather than "No results"', (
    tester,
  ) async {
    await tester.pumpWidget(
      buildSearchHarness(
        threadMatches: (ref) async => throw const StorageFailure('disk'),
      ),
    );
    await search(tester, 'doc');
    await tester.pumpAndSettle();
    expect(find.text("Couldn't search messages"), findsWidgets);
    expect(find.textContaining('No results'), findsNothing);
    expect(find.text('Retry'), findsOneWidget);
  });

  group('older history', () {
    late _Repo repo;
    late Completer<Result<int>> page;

    setUp(() {
      repo = _Repo();
      when(() => repo.timelineExtent(any(), any())).thenAnswer(
        (_) async =>
            const Ok(ChatTimelineExtent(count: 2, oldestServerId: 1001)),
      );
      when(
        () => repo.messageCount(any(), any()),
      ).thenAnswer((_) async => const Ok(120));
      when(
        () => repo.loadOlderMessages(
          any(),
          any(),
          beforeServerId: any(named: 'beforeServerId'),
          pageSize: any(named: 'pageSize'),
        ),
      ).thenAnswer((_) => page.future);
    });

    Future<void> searchOlder(
      WidgetTester tester, {
      VoidCallback? onSearch,
      ChatSearchPeriod period = ChatSearchPeriod.all,
    }) async {
      // Made in the test's zone: one made in setUp would complete outside
      // the fake clock the test pumps.
      page = Completer();
      await tester.pumpWidget(
        buildSearchHarness(
          repository: repo,
          onSearch: onSearch,
          period: period,
        ),
      );
      await search(tester, 'not stored yet');
      // Not settled: back to a date, the progress has no end to show and
      // runs until the page in flight lands.
      for (var i = 0; i < 4; i++) {
        await tester.pump();
      }
    }

    const downloading = 'Downloading older messages…';

    Future<Result<int>> loadOlder() => repo.loadOlderMessages(
      any(),
      any(),
      beforeServerId: any(named: 'beforeServerId'),
      pageSize: any(named: 'pageSize'),
    );

    testWidgets('starts at once while a chat is searched, 200 a page', (
      tester,
    ) async {
      await searchOlder(tester);

      expect(find.text('No results'), findsOneWidget);
      expect(find.text(downloading), findsOneWidget);
      expect(find.text('2 of 120'), findsOneWidget);
      verify(
        () => repo.loadOlderMessages(
          'acc1',
          'g1',
          beforeServerId: 1001,
          pageSize: 200,
        ),
      ).called(1);
    });

    testWidgets('has room for every state in Vietnamese', (tester) async {
      when(() => repo.timelineExtent(any(), any())).thenAnswer(
        (_) async =>
            const Ok(ChatTimelineExtent(count: 88000, oldestServerId: 1001)),
      );
      when(
        () => repo.messageCount(any(), any()),
      ).thenAnswer((_) async => const Ok(120000));
      page = Completer();
      await tester.pumpWidget(
        buildSearchHarness(
          locale: 'vi',
          repository: repo,
          period: ChatSearchPeriod.quarter,
          threadMatches: (_) async => (messages: many(100), hasMore: true),
        ),
      );
      final l = lookupAppL10n(const Locale('vi'));
      Future<void> settle() async {
        for (var i = 0; i < 4; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
      }

      await search(tester, 'doc');
      await settle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await settle();
      expect(find.text(l.chatSearchMatchesMore(100, 100)), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text(l.chatHistoryDownloadStopShort));
      await settle();
      expect(find.text(l.chatHistoryDownloadResume), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text(l.chatHistoryDownloadResume));
      await settle();
      page.complete(const Err(NetworkFailure('offline')));
      await settle();
      expect(find.text(l.retry), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('asks nothing when the history is already stored', (
      tester,
    ) async {
      when(() => repo.timelineExtent(any(), any())).thenAnswer(
        (_) async => const Ok(
          ChatTimelineExtent(count: 2, oldestServerId: 1, reachesStart: true),
        ),
      );
      await searchOlder(tester);
      expect(find.text(downloading), findsNothing);
      verifyNever(loadOlder);
    });

    testWidgets('a time range downloads only back to its start', (
      tester,
    ) async {
      // Stored back 10 days: enough for the past 7 days, not for 30.
      when(() => repo.timelineExtent(any(), any())).thenAnswer(
        (_) async => Ok(
          ChatTimelineExtent(
            count: 2,
            oldestServerId: 1001,
            oldestSentAt: DateTime.now().subtract(const Duration(days: 10)),
          ),
        ),
      );
      await searchOlder(tester, period: ChatSearchPeriod.month);
      // A month back is further than what is stored: it downloads.
      expect(find.text('Loaded 2 older messages…'), findsOneWidget);

      // The running download's progress never settles: pump the menu open.
      await tester.tap(find.text('Past 30 days'));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.text('Past 7 days').last);
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      // A week back is stored already: nothing left to download.
      expect(find.textContaining('older messages…'), findsNothing);
    });

    testWidgets('stopped, it stays stopped until resumed', (tester) async {
      await searchOlder(tester);
      await tester.tap(find.text('Stop'));
      await tester.pumpAndSettle();

      expect(find.text(downloading), findsNothing);
      expect(find.text('Stopped loading older messages'), findsOneWidget);
      verify(loadOlder).called(1);

      page = Completer();
      await tester.tap(find.text('Resume'));
      await tester.pump();
      await tester.pump();
      expect(find.text(downloading), findsOneWidget);
    });

    testWidgets('once downloaded the search runs again', (tester) async {
      var searches = 0;
      await searchOlder(tester, onSearch: () => searches++);
      final before = searches;
      page.complete(const Ok(0)); // nothing older: the start
      await tester.pumpAndSettle();

      expect(searches, greaterThan(before));
      expect(find.text(downloading), findsNothing);
    });

    testWidgets('a failed download says so and can be retried', (tester) async {
      await searchOlder(tester);
      page.complete(const Err(NetworkFailure('Chat is offline')));
      await tester.pumpAndSettle();

      expect(find.text("Couldn't download older messages"), findsOneWidget);
      page = Completer();
      await tester.tap(find.text('Retry'));
      await tester.pump();
      await tester.pump();
      expect(find.text(downloading), findsOneWidget);
    });
  });
}
