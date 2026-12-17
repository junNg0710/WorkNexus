import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/features/chat/domain/entities/chat_message.dart';
import 'package:work_nexus/features/chat/domain/entities/chat_message_translation.dart';
import 'package:work_nexus/features/chat/domain/entities/chat_user.dart';
import 'package:work_nexus/features/chat/domain/entities/message_reaction.dart';
import 'package:work_nexus/features/chat/domain/repositories/chat_repository.dart';
import 'package:work_nexus/features/chat/domain/value_objects/message_content.dart';
import 'package:work_nexus/features/chat/presentation/providers/chat_providers.dart';
import 'package:work_nexus/features/chat/presentation/providers/message_translation_controller.dart';
import 'package:work_nexus/features/chat/presentation/widgets/chat_layout.dart';
import 'package:work_nexus/features/chat/presentation/widgets/message_bubble_box.dart';
import 'package:work_nexus/features/chat/presentation/widgets/message_send_state.dart';
import 'package:work_nexus/features/chat/presentation/widgets/reply_thread_bubble.dart';
import 'package:work_nexus/features/chat/presentation/widgets/reply_thread_message.dart';
import 'package:work_nexus/features/chat/presentation/widgets/reply_thread_root.dart';
import 'package:work_nexus/l10n/app_localizations.dart';

class _MockRepository extends Mock implements ChatRepository {}

const _chat = (accountId: 'a', chatGid: 'c');

const _users = {
  2: ChatUser(accountId: 'a', userId: 2, account: 'bao', realname: 'Bảo'),
};

ChatMessage _message(int id, {SendState sendState = SendState.sent}) =>
    ChatMessage(
      accountId: 'a',
      chatGid: 'c',
      gid: 'm$id',
      senderId: 2,
      sentAt: DateTime(2024),
      content: const MessageContent.text('nhờ bạn xem'),
      isMine: false,
      serverId: id,
      sendState: sendState,
    );

Widget _root(ChatMessage message) =>
    ReplyThreadRoot(chat: _chat, message: message, users: _users, rootId: 1);

Widget _reply(ChatMessage message, {bool firstOfRun = true}) =>
    ReplyThreadMessage(
      chat: _chat,
      message: message,
      users: _users,
      rootId: 1,
      firstOfRun: firstOfRun,
    );

void main() {
  Future<ProviderContainer> pump(
    WidgetTester tester,
    Widget child, {
    bool infoRoom = true,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          chatRepositoryProvider.overrideWithValue(_MockRepository()),
          chatCanSendProvider(_chat).overrideWithValue(true),
          chatCanPinProvider(_chat).overrideWith((ref) => false),
          chatReactionsOnProvider.overrideWithValue(true),
          chatReactionsProvider(_chat).overrideWith(
            (ref) => Stream.value(const {
              1: [
                MessageReaction(emoji: '👍', userIds: [2, 3]),
              ],
            }),
          ),
          messageTranslationProvider.overrideWith(
            (ref, message) => Stream.value(
              ChatMessageTranslation(
                accountId: 'a',
                gid: message.gid,
                targetLang: 'en',
                text: 'please have a look',
                createdAt: DateTime(2024),
              ),
            ),
          ),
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
            body: ChatLayoutScope(
              layout: ChatLayout(compactList: false, infoRoom: infoRoom),
              child: child,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ReplyThreadBubble)),
    );
    container
      ..listen(openReplyThreadProvider(_chat), (_, _) {})
      ..listen(chatJumpRequestProvider(_chat), (_, _) {});
    return container;
  }

  testWidgets('shows the translation and the reactions, as in the chat', (
    tester,
  ) async {
    await pump(tester, _root(_message(1)));
    expect(find.text('please have a look', findRichText: true), findsOneWidget);
    expect(find.text('2'), findsOneWidget, reason: 'two people reacted');
    expect(find.byType(MessageSendState), findsNothing);
  });

  testWidgets('a reply that did not go out says so', (tester) async {
    await pump(tester, _reply(_message(2, sendState: SendState.failed)));
    expect(find.text('Not sent'), findsOneWidget);
  });

  testWidgets('the first message leads back to the chat, out of the way of a '
      'panel over it', (tester) async {
    final container = await pump(tester, _root(_message(1)), infoRoom: false);
    container.read(openReplyThreadProvider(_chat).notifier).state = 1;
    await tester.tap(find.byTooltip('View in chat'));
    expect(container.read(chatJumpRequestProvider(_chat)), 1);
    expect(container.read(openReplyThreadProvider(_chat)), isNull);
  });

  testWidgets('a reply leads back to the chat once pointed at', (tester) async {
    final container = await pump(tester, _reply(_message(2)));
    expect(find.byTooltip('View in chat'), findsNothing);

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(find.byType(MessageBubbleBox)));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('View in chat'));
    expect(container.read(chatJumpRequestProvider(_chat)), 2);
  });

  testWidgets('replies stand on their sender\'s side; a run is named once', (
    tester,
  ) async {
    Rect bubble() => tester.getRect(find.byType(MessageBubbleBox));

    await pump(tester, _reply(_message(2)));
    expect(find.text('Bảo'), findsOneWidget);
    final theirs = bubble();

    await pump(tester, _reply(_message(3), firstOfRun: false));
    expect(find.text('Bảo'), findsNothing);
    expect(bubble().left, theirs.left);

    await pump(tester, _reply(_message(4).copyWith(isMine: true)));
    expect(find.text('Bảo'), findsNothing, reason: 'the time says enough');
    expect(bubble().right, greaterThan(theirs.right));
  });
}
