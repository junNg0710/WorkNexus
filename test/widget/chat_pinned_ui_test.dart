import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/features/chat/domain/entities/chat_message.dart';
import 'package:work_nexus/features/chat/domain/entities/chat_user.dart';
import 'package:work_nexus/features/chat/domain/value_objects/message_content.dart';
import 'package:work_nexus/features/chat/presentation/providers/chat_ai_providers.dart';
import 'package:work_nexus/features/chat/presentation/providers/chat_older_providers.dart';
import 'package:work_nexus/features/chat/presentation/providers/chat_providers.dart';
import 'package:work_nexus/features/chat/presentation/providers/chat_work_providers.dart';
import 'package:work_nexus/features/chat/presentation/widgets/chat_layout.dart';
import 'package:work_nexus/features/chat/presentation/widgets/chat_strip.dart';
import 'package:work_nexus/features/chat/presentation/widgets/chat_strip_frame.dart';
import 'package:work_nexus/features/chat/presentation/widgets/pinned_message_card.dart';
import 'package:work_nexus/l10n/app_localizations.dart';

void main() {
  const thread = (accountId: 'acc1', chatGid: 'g1');
  const users = {
    101: ChatUser(
      accountId: 'acc1',
      userId: 101,
      account: 'thanh',
      realname: 'Thành',
    ),
  };

  ChatMessage pinned(int id, String text) => ChatMessage(
    accountId: 'acc1',
    gid: 'msg-$id',
    chatGid: 'g1',
    senderId: 101,
    // A past year, so the date shows in full whatever today is.
    sentAt: DateTime(2024, 5, 29, 9, 56),
    content: MessageContent.text(text),
    isMine: false,
    serverId: id,
    index: id,
  );

  Widget harness(Widget child, {List<ChatMessage> messages = const []}) =>
      ProviderScope(
        overrides: [
          for (final m in messages)
            chatMessageByIdProvider((
              chat: thread,
              serverId: m.serverId!,
            )).overrideWith((ref) => Stream.value(m)),
          chatCanPinProvider(thread).overrideWith((ref) => false),
          chatWorkLinksProvider(thread).overrideWithValue(const AsyncData([])),
          chatHasOlderProvider(thread).overrideWithValue(false),
          chatAiPeopleProvider.overrideWith(
            (ref, accountId) => (selfName: 'An', nameOf: (id) => 'User $id'),
          ),
        ],
        child: MaterialApp(
          localizationsDelegates: AppL10n.localizationsDelegates,
          supportedLocales: AppL10n.supportedLocales,
          locale: const Locale('en'),
          theme: buildAppTheme(
            variant: AppThemeVariant.light,
            surface: SurfaceStyle.outline,
            density: AppDensity.comfortable,
          ),
          home: Scaffold(
            body: ChatLayoutScope(
              layout: const ChatLayout(compactList: false, infoRoom: false),
              child: child,
            ),
          ),
        ),
      );

  testWidgets('the strip shows the latest pin, and a click turns to the next', (
    tester,
  ) async {
    await tester.pumpWidget(
      harness(
        const ChatStrip(thread: thread, pinnedIds: [1, 2, 3], users: users),
        messages: [pinned(1, 'first'), pinned(2, 'second'), pinned(3, 'third')],
      ),
    );
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ChatStrip)),
    );

    // As the open chat does, which shows the panel.
    container.listen(chatSidePanelProvider(thread), (_, _) {});

    expect(find.textContaining('Thành third'), findsOneWidget);
    expect(find.text('3 pins'), findsOneWidget);

    await tester.tap(find.textContaining('Thành third'));
    await tester.pumpAndSettle();
    expect(container.read(chatJumpRequestProvider(thread)), 3);
    expect(find.textContaining('Thành second'), findsOneWidget);

    await tester.tap(find.text('3 pins'));
    await tester.pumpAndSettle();
    expect(container.read(chatSidePanelProvider(thread)), ChatSidePanel.pinned);
  });

  testWidgets('a single pin offers its details, not a count', (tester) async {
    await tester.pumpWidget(
      harness(
        const ChatStrip(thread: thread, pinnedIds: [1], users: users),
        messages: [pinned(1, 'only')],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Details'), findsOneWidget);
    expect(find.textContaining('pins'), findsNothing);
  });

  testWidgets('no pins: no strip', (tester) async {
    await tester.pumpWidget(
      harness(const ChatStrip(thread: thread, pinnedIds: [], users: users)),
    );
    expect(find.byType(ChatStripFrame), findsNothing);
  });

  testWidgets('a card says when the message was sent and links back to it', (
    tester,
  ) async {
    final message = pinned(7, 'https://meet.google.com/xde');
    await tester.pumpWidget(
      harness(
        PinnedMessageCard(thread: thread, message: message, users: users),
      ),
    );

    expect(find.text('Thành'), findsOneWidget);
    expect(find.text('https://meet.google.com/xde'), findsOneWidget);
    expect(find.text('May 29, 2024 at 09:56'), findsOneWidget);
    // Not someone who may pin here.
    expect(find.byIcon(LucideIcons.pinOff300), findsNothing);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(PinnedMessageCard)),
    );
    expect(find.byTooltip('View in chat'), findsOneWidget);
    // Anywhere on the card, not just the button.
    await tester.tap(find.text('May 29, 2024 at 09:56'));
    expect(container.read(chatJumpRequestProvider(thread)), 7);
  });

  testWidgets('a card without a server id has no link back', (tester) async {
    final message = pinned(8, 'plain words').copyWith(serverId: null);
    await tester.pumpWidget(
      harness(
        PinnedMessageCard(thread: thread, message: message, users: users),
      ),
    );

    expect(find.text('plain words'), findsOneWidget);
    expect(find.byTooltip('View in chat'), findsNothing);
  });
}
