import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/database/database.dart';
import 'package:work_nexus/core/settings/app_settings.dart';
import 'package:work_nexus/core/settings/chat_appearance.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/features/chat/domain/entities/chat_message.dart';
import 'package:work_nexus/features/chat/domain/entities/chat_user.dart';
import 'package:work_nexus/features/chat/domain/value_objects/message_content.dart';
import 'package:work_nexus/features/chat/presentation/widgets/bubble_tail.dart';
import 'package:work_nexus/features/chat/presentation/widgets/chat_avatar.dart';
import 'package:work_nexus/features/chat/presentation/widgets/chat_media_frame.dart';
import 'package:work_nexus/features/chat/presentation/widgets/message_action_bar.dart';
import 'package:work_nexus/features/chat/presentation/widgets/message_bubble.dart';
import 'package:work_nexus/features/chat/presentation/widgets/message_bubble_box.dart';
import 'package:work_nexus/features/chat/presentation/widgets/message_footer.dart';
import 'package:work_nexus/features/chat/presentation/widgets/message_later_time.dart';
import 'package:work_nexus/features/chat/presentation/widgets/message_overhang.dart';
import 'package:work_nexus/features/chat/presentation/widgets/message_room.dart';
import 'package:work_nexus/features/chat/presentation/widgets/message_send_state.dart';
import 'package:work_nexus/features/chat/presentation/widgets/ticket_preview_card.dart';
import 'package:work_nexus/features/chat/presentation/widgets/zentao_ticket_card.dart';
import 'package:work_nexus/l10n/app_localizations.dart';

import '../support/di_test_harness.dart';

const _users = {
  31: ChatUser(accountId: 'a', userId: 31, account: 'dyno', realname: 'Dyno'),
};

ChatMessage _message(
  MessageContent content, {
  bool mine = false,
  SendState sendState = SendState.sent,
}) => ChatMessage(
  accountId: 'a',
  gid: 'g1',
  chatGid: 'c1',
  senderId: 31,
  sentAt: DateTime(2026, 10, 13, 13, 42),
  content: content,
  isMine: mine,
  sendState: sendState,
);

/// [child] alone or, with [by], scrolled that far out of view.
class _Scrolled extends StatelessWidget {
  const _Scrolled({required this.by, this.listWidth, required this.child});

  final double? by;

  /// Set to have it as a row of a list this wide, as the chat does.
  final double? listWidth;
  final Widget child;

  @override
  Widget build(BuildContext context) => listWidth != null
      ? SizedBox(
          width: listWidth,
          child: MessageRoomScope(
            child: CustomScrollView(
              slivers: [
                SliverOverhangs(
                  sliver: SliverList.list(
                    children: [child, const SizedBox(height: 80)],
                  ),
                ),
              ],
            ),
          ),
        )
      : by == null
      ? child
      : SingleChildScrollView(
          controller: ScrollController(initialScrollOffset: by!),
          child: child,
        );
}

void main() {
  late AppDatabase db;

  setUp(() async => db = await setUpTestLocator());
  tearDown(() async => resetTestLocator(db));

  /// A group message from Dyno, as the first and last of its run.
  Future<void> pump(
    WidgetTester tester,
    MessageContent content, {
    required ChatAppearance appearance,
    bool mine = false,
    bool firstOfRun = true,
    bool showSender = true,
    SendState sendState = SendState.sent,
    double? scrolled,
    double? inList,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          initialAppSettingsProvider.overrideWithValue(
            AppSettings(chatAppearance: appearance),
          ),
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
            body: _Scrolled(
              by: scrolled,
              listWidth: inList,
              child: MessageBubble(
                chat: (accountId: 'a', chatGid: 'c1'),
                message: _message(content, mine: mine, sendState: sendState),
                users: _users,
                firstOfRun: firstOfRun,
                showSender: showSender,
                onOpenThread: (_) {},
                onReply: (_) {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  for (final appearance in ChatAppearance.values) {
    for (final mine in [false, true]) {
      testWidgets('${appearance.name}: a linked bug has its card under '
          '${mine ? 'my own' : 'the'} bubble', (tester) async {
        await pump(
          tester,
          const MessageContent.text(
            'look https://zt.example.com/zentao/bug-view-6466.html',
          ),
          appearance: appearance,
          mine: mine,
        );
        final card = find.byType(TicketPreviewCard);
        expect(card, findsOneWidget);
        expect(find.byType(ZenTaoTicketCard), findsNothing);
        final bubble = find.byType(MessageBubbleBox);
        expect(find.descendant(of: bubble, matching: card), findsNothing);
        expect(
          tester.getTopLeft(card).dy,
          greaterThan(tester.getBottomLeft(bubble).dy),
        );
        await disposeTree(tester);
      });
    }
  }

  // Telegram and Zalo put the sender's name inside the bubble.
  for (final appearance in [ChatAppearance.telegram, ChatAppearance.zalo]) {
    testWidgets('${appearance.name}: a bare media message still names its '
        'sender', (tester) async {
      await pump(
        tester,
        const MessageContent.emoji('👍'),
        appearance: appearance,
      );
      expect(find.text('Dyno'), findsOneWidget);
      await disposeTree(tester);
    });
  }

  testWidgets('hovering the avatar names the sender, not "Profile"', (
    tester,
  ) async {
    await pump(
      tester,
      const MessageContent.text('hello'),
      appearance: ChatAppearance.zalo,
    );
    expect(find.byTooltip('Dyno'), findsOneWidget);
    expect(find.byTooltip('Profile'), findsNothing);
    // The name over the message says it already: no tooltip repeats it.
    expect(
      find.ancestor(of: find.text('Dyno'), matching: find.byType(Tooltip)),
      findsNothing,
    );
    await disposeTree(tester);
  });

  testWidgets('zentao: own messages sit on the left under a name and time '
      'header', (tester) async {
    await pump(
      tester,
      const MessageContent.text('hello'),
      appearance: ChatAppearance.zentao,
      mine: true,
    );
    expect(find.text('Dyno'), findsOneWidget);
    expect(find.text('13:42'), findsOneWidget);
    // The text starts at the left, after the avatar, not by the right edge.
    final width = tester.getSize(find.byType(MaterialApp)).width;
    expect(tester.getTopLeft(find.text('hello')).dx, lessThan(width / 2));
    // The time is in the header, not under the bubble.
    expect(find.text('13:42'), findsOneWidget);
    await disposeTree(tester);
  });

  testWidgets('telegram: own messages stay on the right', (tester) async {
    await pump(
      tester,
      const MessageContent.text('hello'),
      appearance: ChatAppearance.telegram,
      mine: true,
    );
    final width = tester.getSize(find.byType(MaterialApp)).width;
    expect(tester.getTopRight(find.text('hello')).dx, greaterThan(width / 2));
    await disposeTree(tester);
  });

  for (final look in ChatAppearance.values) {
    testWidgets('${look.name}: a line round a picture and a video keeps them '
        'apart from what is behind', (tester) async {
      for (final content in const [
        MessageContent.image(
          fileId: 1,
          name: 'a.png',
          size: 10,
          time: 0,
          width: 300,
          height: 200,
        ),
        MessageContent.file(fileId: 2, name: 'a.mp4', size: 10, time: 0),
      ]) {
        await pump(tester, content, appearance: look);
        final frame = find.byType(ChatMediaFrame);
        final box = tester.widget<DecoratedBox>(
          find.descendant(of: frame, matching: find.byType(DecoratedBox)).first,
        );
        expect(box.position, DecorationPosition.foreground);
        final decoration = box.decoration as BoxDecoration;
        expect((decoration.border! as Border).top.color.a, greaterThan(0.2));
        expect(
          decoration.borderRadius,
          BorderRadius.circular(look == ChatAppearance.tbchat ? 8 : 12),
        );
        await disposeTree(tester);
      }
    });
  }

  testWidgets('a sticker has no line round it', (tester) async {
    for (final name in const ['wn-sticker_cat.png', '024.webp']) {
      await pump(
        tester,
        MessageContent.image(
          fileId: 1,
          name: name,
          size: 10,
          time: 0,
          width: 240,
          height: 240,
        ),
        appearance: ChatAppearance.tbchat,
      );
      final frame = find.byType(ChatMediaFrame);
      final boxes = tester.widgetList<DecoratedBox>(
        find.descendant(of: frame, matching: find.byType(DecoratedBox)),
      );
      expect(
        boxes.map((b) => (b.decoration as BoxDecoration).border),
        everyElement(isNull),
        reason: name,
      );
      await disposeTree(tester);
    }
  });

  testWidgets('tbchat: the avatar lines up with the bubble, under the name', (
    tester,
  ) async {
    await pump(
      tester,
      const MessageContent.text('hello'),
      appearance: ChatAppearance.tbchat,
    );
    final avatarTop = tester.getTopLeft(find.byType(ChatAvatar)).dy;
    final bubbleTop = tester.getTopLeft(find.byType(MessageBubbleBox)).dy;
    expect(avatarTop, bubbleTop);
    expect(
      tester.getBottomLeft(find.text('Dyno')).dy,
      lessThanOrEqualTo(avatarTop),
    );
    // Indented to the bubble's edge, past the tail's room in the box.
    expect(
      tester.getTopLeft(find.text('Dyno')).dx,
      moreOrLessEquals(
        tester.getTopLeft(find.byType(MessageBubbleBox)).dx + BubbleTail.width,
      ),
    );
    await disposeTree(tester);
  });

  testWidgets('tbchat: the time stands by the name over a run, alone where '
      'there is no name, and never in the bubble', (tester) async {
    Future<Rect> time({bool mine = false, bool group = true}) async {
      await pump(
        tester,
        const MessageContent.text('hello'),
        appearance: ChatAppearance.tbchat,
        mine: mine,
        showSender: group,
      );
      final bubble = find.byType(MessageBubbleBox);
      expect(
        find.descendant(of: bubble, matching: find.text('13:42')),
        findsNothing,
      );
      expect(tester.getRect(bubble).height, lessThan(48), reason: 'one line');
      final at = tester.getRect(find.text('13:42'));
      expect(at.bottom, lessThanOrEqualTo(tester.getRect(bubble).top));
      return at;
    }

    final theirs = await time();
    final name = tester.getRect(find.text('Dyno'));
    expect(theirs.left, greaterThan(name.right));
    expect(theirs.center.dy, closeTo(name.center.dy, 3));
    await disposeTree(tester);

    final own = await time(mine: true);
    expect(find.text('Dyno'), findsNothing);
    expect(
      own.right,
      closeTo(
        tester.getRect(find.byType(MessageBubbleBox)).right - BubbleTail.width,
        1,
      ),
    );
    await disposeTree(tester);

    await time(group: false);
    expect(find.text('Dyno'), findsNothing);
    await disposeTree(tester);
  });

  for (final look in [ChatAppearance.worknexus, ChatAppearance.tbchat]) {
    testWidgets('${look.name}: a later message of a run tells its time in the '
        'avatar\'s place while pointed at', (tester) async {
      await pump(
        tester,
        const MessageContent.text('hello'),
        appearance: look,
        firstOfRun: false,
      );
      double shown() => tester
          .widget<AnimatedOpacity>(
            find.ancestor(
              of: find.text('13:42'),
              matching: find.byType(AnimatedOpacity),
            ),
          )
          .opacity;
      expect(shown(), 0);
      final bubble = tester.getRect(find.byType(MessageBubbleBox));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(790, 590));
      await mouse.moveTo(bubble.center);
      await tester.pumpAndSettle();
      expect(shown(), 1);
      final time = tester.getRect(find.text('13:42'));
      expect(time.right, lessThanOrEqualTo(bubble.left + BubbleTail.width));
      expect(
        time.center.dy,
        closeTo(tester.getRect(find.text('hello')).center.dy, 3),
      );
      await mouse.moveTo(const Offset(-10, -10));
      await tester.pumpAndSettle();
      expect(shown(), 0);
      await disposeTree(tester);
    });

    testWidgets('${look.name}: it stays while the pointer goes to the buttons '
        'and back, in any width', (tester) async {
      for (final width in [480.0, 700.0]) {
        await pump(
          tester,
          const MessageContent.text('hello there, how are you'),
          appearance: look,
          firstOfRun: false,
          inList: width,
        );
        double shown() => tester
            .widget<AnimatedOpacity>(
              find.ancestor(
                of: find.text('13:42'),
                matching: find.byType(AnimatedOpacity),
              ),
            )
            .opacity;
        final bubble = tester.getRect(find.byType(MessageBubbleBox));
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: const Offset(790, 590));
        await mouse.moveTo(bubble.center);
        await tester.pumpAndSettle();
        final bar = tester.getRect(find.byType(MessageActionBar));
        for (final at in [
          bar.bottomCenter - const Offset(0, 2),
          bubble.center,
          bar.bottomCenter - const Offset(0, 2),
        ]) {
          await mouse.moveTo(at);
          await tester.pumpAndSettle();
          expect(shown(), 1, reason: '$width at $at');
          expect(find.byType(MessageActionBar), findsOneWidget);
        }
        await mouse.moveTo(const Offset(790, 590));
        await tester.pumpAndSettle();
        expect(shown(), 0);
        expect(find.byType(MessageActionBar), findsNothing);
        await mouse.removePointer();
        await disposeTree(tester);
      }
    });

    testWidgets('${look.name}: and in a tooltip over it where there is no '
        'avatar\'s place', (tester) async {
      await pump(
        tester,
        const MessageContent.text('hello'),
        appearance: look,
        mine: true,
        firstOfRun: false,
      );
      expect(find.text('13:42'), findsNothing);
      final bubble = tester.getRect(find.byType(MessageBubbleBox));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(10, 590));
      await mouse.moveTo(bubble.center);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text('13:42'), findsOneWidget);
      await mouse.moveTo(const Offset(10, 590));
      await tester.pumpAndSettle();
      await disposeTree(tester);
    });
  }

  testWidgets('the tooltip stays on screen over a message whose top is not', (
    tester,
  ) async {
    await pump(
      tester,
      MessageContent.text('dòng\n' * 60),
      appearance: ChatAppearance.tbchat,
      mine: true,
      firstOfRun: false,
      scrolled: 700,
    );
    final bubble = tester.getRect(find.byType(MessageBubbleBox));
    expect(bubble.top, lessThan(0));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(10, 590));
    await mouse.moveTo(Offset(bubble.center.dx, 300));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(tester.getRect(find.text('13:42')).top, greaterThanOrEqualTo(0));
    await mouse.moveTo(const Offset(-10, -10));
    await tester.pumpAndSettle();
    await disposeTree(tester);
  });

  for (final mine in [false, true]) {
    testWidgets('the time of ${mine ? 'an own' : 'a'} later message is read '
        'out with it', (tester) async {
      final semantics = tester.ensureSemantics();
      await pump(
        tester,
        const MessageContent.text('hello'),
        appearance: ChatAppearance.worknexus,
        mine: mine,
        firstOfRun: false,
      );
      expect(
        mine ? find.byTooltip('13:42') : find.bySemanticsLabel(RegExp('13:42')),
        findsOneWidget,
      );
      await disposeTree(tester);
      semantics.dispose();
    });
  }

  testWidgets('a style that gives every message its time has no second way to '
      'tell it', (tester) async {
    await pump(
      tester,
      const MessageContent.text('hello'),
      appearance: ChatAppearance.telegram,
      firstOfRun: false,
    );
    expect(find.text('13:42'), findsWidgets);
    expect(find.byType(MessageLaterTime), findsNothing);
    await disposeTree(tester);
  });

  testWidgets('tbchat: a message that failed says so under its bubble and can '
      'be sent again', (tester) async {
    await pump(
      tester,
      const MessageContent.text('hello'),
      appearance: ChatAppearance.tbchat,
      mine: true,
      sendState: SendState.failed,
    );
    final bubble = tester.getRect(find.byType(MessageBubbleBox));
    expect(tester.getRect(find.text('Not sent')).top, greaterThan(bubble.top));
    expect(
      find.descendant(
        of: find.byType(MessageBubbleBox),
        matching: find.text('Not sent'),
      ),
      findsNothing,
    );
    expect(find.text('Retry'), findsOneWidget);
    await disposeTree(tester);
  });

  // Styles whose own apps tell it in the bubble keep doing so.
  for (final look in [
    ChatAppearance.telegram,
    ChatAppearance.zalo,
    ChatAppearance.zentao,
    ChatAppearance.wechat,
  ]) {
    testWidgets('${look.name}: a message that failed says so in its bubble', (
      tester,
    ) async {
      await pump(
        tester,
        const MessageContent.text('hello'),
        appearance: look,
        mine: true,
        sendState: SendState.failed,
      );
      expect(
        find.descendant(
          of: find.byType(MessageBubbleBox),
          matching: find.byType(MessageFooter),
        ),
        findsWidgets,
      );
      expect(find.byType(MessageSendState), findsNothing);
      await disposeTree(tester);
    });
  }
}
