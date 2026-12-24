import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/error/result.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/features/chat/domain/entities/chat_conversation.dart';
import 'package:work_nexus/features/chat/domain/entities/chat_message.dart';
import 'package:work_nexus/features/chat/domain/entities/chat_user.dart';
import 'package:work_nexus/features/chat/domain/entities/message_reaction.dart';
import 'package:work_nexus/features/chat/domain/repositories/chat_repository.dart';
import 'package:work_nexus/features/chat/domain/value_objects/chat_typing_signal.dart';
import 'package:work_nexus/features/chat/domain/value_objects/message_content.dart';
import 'package:work_nexus/features/chat/presentation/providers/chat_providers.dart';
import 'package:work_nexus/features/chat/presentation/widgets/message_list.dart';
import 'package:work_nexus/features/chat/presentation/widgets/messages_behind_input.dart';
import 'package:work_nexus/features/chat/presentation/widgets/scroll_to_latest_button.dart';
import 'package:work_nexus/l10n/app_localizations.dart';

/// A 1×1 PNG, for the pictures' thumbnails.
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
);

/// Serves one chat: its latest messages (after [liveDelay], as a query
/// takes a moment) and then each [push]; a window of them by index.
class _Repo extends Fake implements ChatRepository {
  List<ChatMessage> live = const [];
  final _updates = StreamController<List<ChatMessage>>.broadcast();
  Duration liveDelay = Duration.zero;

  void push(List<ChatMessage> rows) {
    live = rows;
    _updates.add(rows);
  }

  @override
  Stream<List<ChatMessage>> watchMessages(
    String accountId,
    String chatGid, {
    int limit = 50,
    bool reactions = true,
  }) async* {
    if (liveDelay > Duration.zero) await Future<void>.delayed(liveDelay);
    yield live;
    yield* _updates.stream;
  }

  @override
  Stream<List<ChatMessage>> watchMessagesInRange(
    String accountId,
    String chatGid, {
    required int fromIndex,
    required int toIndex,
    bool reactions = true,
  }) => Stream.value([
    for (final m in live)
      if ((m.index ?? 0) >= fromIndex && (m.index ?? 0) <= toIndex) m,
  ]);

  @override
  Stream<List<ChatConversation>> watchConversations(String accountId) =>
      Stream.value(const []);

  @override
  Stream<List<ChatUser>> watchUsers(String accountId) => Stream.value([
    for (var id = 1; id <= 3; id++)
      ChatUser(accountId: 'acc', userId: id, account: 'u$id', realname: 'U$id'),
  ]);

  @override
  Stream<int?> watchSelfUserId(String a) => Stream.value(1);

  @override
  Stream<List<ChatMessage>> watchReplies(String a, String c) =>
      Stream.value(const []);

  @override
  Stream<Map<int, List<MessageReaction>>> watchReactions(String a, String c) =>
      Stream.value(const {});

  final typing = StreamController<ChatTypingSignal>.broadcast();

  @override
  Stream<ChatTypingSignal> watchTyping(String accountId) => typing.stream;

  @override
  Future<Result<int>> loadOlderMessages(
    String a,
    String chatGid, {
    int? beforeServerId,
    bool inWindow = false,
    int? pageSize,
  }) async => const Ok(0);

  // A jump window finds nothing newer stored and does not reach the latest.
  @override
  Future<Result<int>> countAdjacentMessages(
    String accountId,
    String chatGid, {
    required int index,
    required bool older,
    required int limit,
  }) async => const Ok(0);

  @override
  Future<Result<int?>> joinWindowToTimeline(
    String accountId,
    String chatGid, {
    required int fromIndex,
    required int toIndex,
  }) async => const Ok(null);

  @override
  Future<Result<int>> loadNewerMessages(
    String accountId,
    String chatGid, {
    required int afterServerId,
  }) async => const Ok(0);

  @override
  Future<Result<void>> markRead(String a, String chatGid) async =>
      const Ok(null);

  @override
  Future<Result<void>> fetchMessages(String a, String c, List<int> ids) async =>
      const Ok(null);
}

/// Rows of mixed heights: one to five lines of text, every ninth a picture
/// (landscape or portrait).
ChatMessage _message(int i, {String? text, bool picture = false}) =>
    ChatMessage(
      accountId: 'acc',
      gid: 'm$i',
      serverId: i,
      index: i,
      chatGid: 'g1',
      senderId: 1 + i % 3,
      isMine: i % 3 == 0,
      sentAt: DateTime(2026, 11, 1, 9).add(Duration(minutes: i)),
      content: (i % 9 == 4 && text == null) || picture
          ? MessageContent.image(
              fileId: 1000 + i,
              name: 'p$i.png',
              size: 1000,
              time: 0,
              width: i.isEven ? 360 : 240,
              height: i.isEven ? 240 : 360,
            )
          : MessageContent.text(text ?? 'msg $i. ${'word ' * (i % 5 * 18)}'),
    );

const _thread = (accountId: 'acc', chatGid: 'g1');

/// What the message input covers at the list's bottom.
const double _covered = 80;

void main() {
  late _Repo repo;
  late ProviderContainer container;

  setUp(() {
    repo = _Repo()..live = [for (var i = 0; i < 300; i++) _message(i)];
    container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        chatRepositoryProvider.overrideWithValue(repo),
        chatReactionsOnProvider.overrideWithValue(false),
        chatAttachmentProvider.overrideWith((ref, key) async => Ok(_png)),
        chatDownloadProgressProvider.overrideWith(
          (ref, key) => const Stream<double>.empty(),
        ),
      ],
    );
  });

  tearDown(() => container.dispose());

  final list = find.byWidgetPredicate(
    (w) => w is Scrollable && w.axisDirection == AxisDirection.up,
  );

  double pixels(WidgetTester tester) =>
      tester.state<ScrollableState>(list).position.pixels;

  Future<void> pumpChat(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1000, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppL10n.localizationsDelegates,
          supportedLocales: AppL10n.supportedLocales,
          theme: buildAppTheme(
            variant: AppThemeVariant.light,
            surface: SurfaceStyle.outline,
            density: AppDensity.comfortable,
          ),
          home: const Scaffold(
            body: CoveredListBottom(
              height: _covered,
              child: MessageList(thread: _thread, showSenders: true),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Scrolls up by hand, [times] drags of 700.
  Future<void> scrollUp(WidgetTester tester, int times) async {
    for (var n = 0; n < times; n++) {
      await tester.drag(list, const Offset(0, 700));
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  Future<void> press(WidgetTester tester) async {
    final button = find.descendant(
      of: find.byType(ScrollToLatestButton),
      matching: find.byType(InkWell),
    );
    expect(button, findsOneWidget, reason: 'the button is shown');
    await tester.tap(button);
  }

  /// At the very bottom: message [newest] fully above the input.
  void expectAtLatest(WidgetTester tester, int newest) {
    expect(pixels(tester), moreOrLessEquals(0, epsilon: 0.5));
    final row = tester.getRect(
      find.textContaining('msg $newest.', findRichText: true),
    );
    final shown = tester.getRect(list);
    expect(row.bottom, lessThanOrEqualTo(shown.bottom - _covered + 0.5));
  }

  /// Frames until it settles; once at the bottom, it never leaves it (no
  /// jump, then a creep).
  Future<void> settleWithoutHop(WidgetTester tester) async {
    var landed = false;
    for (var frame = 0; frame < 120; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
      final at = pixels(tester);
      if (landed) expect(at, moreOrLessEquals(0, epsilon: 0.5));
      landed = landed || at.abs() < 0.5;
    }
    await tester.pumpAndSettle();
  }

  testWidgets('from far up, one press lands at the very bottom', (
    tester,
  ) async {
    await pumpChat(tester);
    await scrollUp(tester, 16);
    expect(pixels(tester), greaterThan(4000));

    await press(tester);
    await tester.pump();
    // Far: there in the first frame.
    expect(pixels(tester), moreOrLessEquals(0, epsilon: 0.5));
    await settleWithoutHop(tester);
    expectAtLatest(tester, 299);
  });

  testWidgets('from a little way up, it glides to the very bottom', (
    tester,
  ) async {
    await pumpChat(tester);
    await scrollUp(tester, 2);
    expect(pixels(tester), inInclusiveRange(400, 4000));

    await press(tester);
    await settleWithoutHop(tester);
    expectAtLatest(tester, 299);
  });

  testWidgets('pressed just after a search jump, the jump lets go', (
    tester,
  ) async {
    await pumpChat(tester);
    container.read(chatJumpRequestProvider(_thread).notifier).state = 150;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    // The button comes up a frame or two after.
    for (var frame = 0; frame < 3; frame++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(pixels(tester), greaterThan(4000));

    // The found message is still held centred (for 3 s).
    await press(tester);
    await settleWithoutHop(tester);
    expectAtLatest(tester, 299);
    // The highlight's timer.
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('from a jump window, it lands at the bottom of the latest', (
    tester,
  ) async {
    await pumpChat(tester);
    container.read(chatMessageWindowProvider(_thread).notifier).state =
        const AroundWindow(from: 200, to: 260);
    await tester.pumpAndSettle();
    expect(find.textContaining('msg 299.', findRichText: true), findsNothing);
    await scrollUp(tester, 2);

    // The latest messages take a moment to come.
    repo.liveDelay = const Duration(milliseconds: 120);
    await press(tester);
    await settleWithoutHop(tester);
    expectAtLatest(tester, 299);
  });

  // From someone else: the reader's own is followed down by itself.
  testWidgets('a message that came while far up is reached too', (
    tester,
  ) async {
    await pumpChat(tester);
    await scrollUp(tester, 16);
    // Tall ones: a long text and a picture, then a short one.
    repo.push([
      ...repo.live,
      _message(301, text: 'msg 301. ${'word ' * 150}'),
      _message(302, picture: true),
      _message(304, text: 'msg 304. just in'),
    ]);
    await tester.pumpAndSettle();

    await press(tester);
    await settleWithoutHop(tester);
    expectAtLatest(tester, 304);
  });

  testWidgets('a message that comes while it glides is reached too', (
    tester,
  ) async {
    await pumpChat(tester);
    await scrollUp(tester, 2);

    await press(tester);
    await tester.pump(const Duration(milliseconds: 100));
    repo.push([...repo.live, _message(301, text: 'msg 301. just in')]);
    await settleWithoutHop(tester);
    expectAtLatest(tester, 301);
  });

  testWidgets('a message below that grew while far up does not stop it', (
    tester,
  ) async {
    await pumpChat(tester);
    await scrollUp(tester, 16);
    // Edited longer while the reader is far above it.
    final grown = [...repo.live];
    grown[295] = _message(295, text: 'msg 295. ${'edited ' * 200}');
    repo.push(grown);
    await tester.pumpAndSettle();

    await press(tester);
    await settleWithoutHop(tester);
    expectAtLatest(tester, 299);
  });

  testWidgets('rows growing after it lands leave it at the bottom', (
    tester,
  ) async {
    await pumpChat(tester);
    await scrollUp(tester, 16);
    await press(tester);
    await settleWithoutHop(tester);

    // A picture's card or an edit makes a row near the bottom taller.
    final grown = [...repo.live];
    grown[297] = _message(297, text: 'msg 297. ${'edited ' * 200}');
    repo.push(grown);
    await settleWithoutHop(tester);
    expectAtLatest(tester, 299);
  });

  testWidgets('someone typing opens below without moving it off', (
    tester,
  ) async {
    await pumpChat(tester);
    await scrollUp(tester, 16);
    repo.typing.add(
      const ChatTypingSignal(chatGid: 'g1', userId: 2, typing: true),
    );
    await tester.pump();

    // The typing row opens once back at the bottom. Its dots never stop:
    // frames, not pumpAndSettle.
    await press(tester);
    for (var frame = 0; frame < 60; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(pixels(tester), moreOrLessEquals(0, epsilon: 0.5));
    }
    expectAtLatest(tester, 299);

    repo.typing.add(
      const ChatTypingSignal(chatGid: 'g1', userId: 2, typing: false),
    );
    await tester.pump(const Duration(seconds: 10));
  });
}
