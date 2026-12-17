import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:work_nexus/core/database/database.dart';
import 'package:work_nexus/core/domain/entities/ticket.dart';
import 'package:work_nexus/core/domain/value_objects/priority.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/domain/value_objects/unified_status.dart';
import 'package:work_nexus/core/navigation/navigation_providers.dart';
import 'package:work_nexus/core/settings/app_settings.dart';
import 'package:work_nexus/core/settings/chat_appearance.dart';
import 'package:work_nexus/core/theme/app_colors.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_radii.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/core/theme/chat_colors.dart';
import 'package:work_nexus/core/theme/chat_preview_colors.dart';
import 'package:work_nexus/core/theme/chat_style_palette.dart';
import 'package:work_nexus/core/tools/tool_module.dart';
import 'package:work_nexus/core/tools/tool_registry_provider.dart';
import 'package:work_nexus/core/widgets/ticket_kind_icon.dart';
import 'package:work_nexus/features/chat/domain/entities/chat_message.dart';
import 'package:work_nexus/features/chat/domain/entities/chat_user.dart';
import 'package:work_nexus/features/chat/domain/entities/link_preview.dart';
import 'package:work_nexus/features/chat/domain/value_objects/message_content.dart';
import 'package:work_nexus/features/chat/presentation/providers/chat_group_providers.dart';
import 'package:work_nexus/features/chat/presentation/providers/chat_providers.dart';
import 'package:work_nexus/features/chat/presentation/providers/chat_work_providers.dart';
import 'package:work_nexus/features/chat/presentation/widgets/bubble_tail.dart';
import 'package:work_nexus/features/chat/presentation/widgets/chat_privacy_mask.dart';
import 'package:work_nexus/features/chat/presentation/widgets/chat_style.dart';
import 'package:work_nexus/features/chat/presentation/widgets/item_preview_card.dart';
import 'package:work_nexus/features/chat/presentation/widgets/link_preview_card.dart';
import 'package:work_nexus/features/chat/presentation/widgets/message_action_bar.dart';
import 'package:work_nexus/features/chat/presentation/widgets/message_bubble.dart';
import 'package:work_nexus/features/chat/presentation/widgets/message_bubble_box.dart';
import 'package:work_nexus/features/chat/presentation/widgets/message_list_item.dart';
import 'package:work_nexus/features/chat/presentation/widgets/preview_frame.dart';
import 'package:work_nexus/features/chat/presentation/widgets/preview_ink.dart';
import 'package:work_nexus/features/chat/presentation/widgets/reaction_chips.dart';
import 'package:work_nexus/features/chat/presentation/widgets/reply_thread_message.dart';
import 'package:work_nexus/features/chat/presentation/widgets/ticket_flow_list.dart';
import 'package:work_nexus/features/chat/presentation/widgets/ticket_flow_row.dart';
import 'package:work_nexus/features/chat/presentation/widgets/ticket_preview_card.dart';
import 'package:work_nexus/features/chat/presentation/widgets/ticket_step_bar.dart';
import 'package:work_nexus/l10n/app_localizations.dart';

import '../support/di_test_harness.dart';

const _users = {
  1: ChatUser(accountId: 'a', userId: 1, account: 'dyno', realname: 'Dyno'),
  2: ChatUser(accountId: 'a', userId: 2, account: 'lisa', realname: 'Lisa'),
};

String _link(int id, String kind) =>
    'https://zt.example.com/zentao/$kind-view-$id.html';

/// The stage every ticket is at.
var stage = 'active';

Ticket _ticket(String url) {
  final link = RegExp(r'(\w+)-view-(\d+)').firstMatch(url)!;
  final id = link[2]!;
  return Ticket(
    id: 'acc:$id',
    accountId: 'acc',
    projectId: 'acc:p',
    providerType: ProviderType.zentao,
    externalKey: id,
    externalType: link[1]!,
    title: 'App treo $id',
    body: '',
    priority: Priority.medium,
    status: UnifiedStatus.todo,
    providerStatus: stage,
    sourceHash: '',
    assignee: id == '1' ? 'dyno' : 'lisa',
  );
}

/// Never done by itself: a test that clicks an action finishes it.
var approving = Completer<bool>();

class _Module extends ToolModule {
  const _Module();

  @override
  ProviderType get providerType => ProviderType.zentao;

  @override
  SectionId get defaultSection => const SectionId('bugs');

  @override
  List<ToolTicketAction> ticketActions(AppL10n l, Ticket ticket) => [
    ToolTicketAction(
      label: 'Resolve',
      icon: LucideIcons.check300,
      primary: true,
      run: (context, {extra}) => approving.future,
    ),
  ];
}

void main() {
  late AppDatabase db;
  late List<String> asked;

  setUp(() async {
    db = await setUpTestLocator();
    asked = [];
    stage = 'active';
  });
  tearDown(() async => resetTestLocator(db));

  /// A group message linking the bugs [ids], from Dyno or, [mine], the user.
  Future<void> pump(
    WidgetTester tester,
    List<int> ids, {
    ChatAppearance appearance = ChatAppearance.tbchat,
    bool mine = false,
    double width = 780,
    bool shown = true,
    String kind = 'bug',
    double corner = kComponentRadiusDefault,
    String? text,
    Widget? body,
    bool loading = false,
    AsyncValue<LinkPreview?> page = const AsyncData(null),
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          initialAppSettingsProvider.overrideWithValue(
            AppSettings(chatAppearance: appearance),
          ),
          chatLinkedTicketProvider.overrideWith((ref, url) {
            asked.add(url);
            return (
              ticket: loading ? null : _ticket(url),
              loading: loading,
              failure: null,
            );
          }),
          chatLinkPreviewProvider.overrideWith(
            (ref, url) => switch (page) {
              AsyncData(:final value) => value,
              _ => Completer<LinkPreview?>().future,
            },
          ),
          chatSelfAccountProvider.overrideWith((ref, id) => 'dyno'),
          chatUsersProvider.overrideWith((ref, id) => Stream.value(_users)),
          toolRegistryProvider.overrideWithValue(const {
            ProviderType.zentao: _Module(),
          }),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppL10n.localizationsDelegates,
          supportedLocales: AppL10n.supportedLocales,
          theme: buildAppTheme(
            variant: AppThemeVariant.light,
            surface: SurfaceStyle.outline,
            density: AppDensity.comfortable,
            componentRadius: corner,
          ),
          home: Scaffold(
            body: SingleChildScrollView(
              child: SizedBox(
                width: width,
                child: !shown
                    ? null
                    : body ??
                          MessageBubble(
                            chat: (accountId: 'a', chatGid: 'c1'),
                            message: ChatMessage(
                              accountId: 'a',
                              gid: 'g1',
                              chatGid: 'c1',
                              serverId: 7,
                              senderId: 1,
                              sentAt: DateTime(2026, 10, 13, 13, 42),
                              content: MessageContent.text(
                                text ??
                                    'check ${ids.map((id) => _link(id, kind)).join(' ')}',
                              ),
                              isMine: mine,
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

  Finder inCard(Finder of) =>
      find.descendant(of: find.byType(TicketPreviewCard), matching: of);

  /// The card the widget of type [inside] is in.
  Finder frameOf(Type inside) => find.ancestor(
    of: find.byType(inside),
    matching: find.byType(PreviewFrame),
  );

  BoxDecoration boxOf(WidgetTester tester, Finder frame) =>
      tester
              .widget<Container>(
                find
                    .descendant(of: frame, matching: find.byType(Container))
                    .first,
              )
              .decoration!
          as BoxDecoration;

  BorderRadius bubbleCorners(WidgetTester tester) => tester
      .widget<MessageBubbleBox>(find.byType(MessageBubbleBox))
      .borderRadius;

  testWidgets('the corners that face each other are square; the last card is '
      "round below, in TBChat whatever the app's corner setting", (
    tester,
  ) async {
    for (final corner in [0.0, kComponentRadiusDefault, 16.0]) {
      for (final (ids, card) in [
        ([2], TicketPreviewCard),
        ([2, 3], TicketFlowList),
      ]) {
        for (final look in [ChatAppearance.tbchat, ChatAppearance.worknexus]) {
          await pump(tester, ids, corner: corner, appearance: look);
          expect(bubbleCorners(tester).bottomLeft, Radius.zero);
          expect(bubbleCorners(tester).bottomRight, Radius.zero);
          expect(
            boxOf(tester, frameOf(card)).borderRadius,
            BorderRadius.vertical(
              bottom: Radius.circular(
                look == ChatAppearance.tbchat ? 8 : corner,
              ),
            ),
          );
          await disposeTree(tester);
        }
      }
    }
    await pump(tester, [], text: 'plain words');
    expect(bubbleCorners(tester), BorderRadius.circular(8));
    await disposeTree(tester);
  });

  for (final look in ChatAppearance.values) {
    for (final mine in [false, true]) {
      testWidgets('${look.name}: ${mine ? 'my' : 'their'} card hangs 3px under '
          "the bubble, at the message's side", (tester) async {
        for (final text in [
          null,
          'https://example.com',
          _link(9, 'story'),
          // A bubble no taller than its one line, whatever is beside it.
          'x https://e.co',
        ]) {
          await pump(tester, [2], appearance: look, mine: mine, text: text);
          final bubble = tester.getRect(find.byType(MessageBubbleBox));
          final card = tester.getRect(find.byType(PreviewFrame));
          expect(card.top - bubble.bottom, moreOrLessEquals(3));
          expect(card.width, 420);
          final atEnd = mine && look != ChatAppearance.zentao;
          // A tail is part of the box it belongs to.
          final tail =
              tester
                      .widget<MessageBubbleBox>(find.byType(MessageBubbleBox))
                      .tail ==
                  null
              ? 0.0
              : BubbleTail.width;
          expect(
            atEnd ? bubble.right - card.right : card.left - bubble.left,
            tail,
          );
          // The line: across the gap and no further, 20 in from that side.
          final line = tester.getRect(
            find.byWidgetPredicate((w) => w is SizedBox && w.width == 1.5),
          );
          expect(line.top, moreOrLessEquals(bubble.bottom));
          expect(line.bottom, moreOrLessEquals(card.top));
          expect(
            atEnd ? card.right - line.right : line.left - card.left,
            moreOrLessEquals(20),
          );
          await disposeTree(tester);
        }
      });
    }
  }

  testWidgets('a card has a fill of its own in TBChat, for own messages too, '
      "and that of the app's cards elsewhere", (tester) async {
    for (final mine in [false, true]) {
      await pump(tester, [2], mine: mine);
      expect(
        boxOf(tester, find.byType(PreviewFrame)).color,
        ChatPreviewColors.tbchatLight,
      );
      await disposeTree(tester);
    }
    for (final look in [ChatAppearance.worknexus, ChatAppearance.zalo]) {
      await pump(tester, [2], appearance: look);
      expect(
        boxOf(tester, find.byType(PreviewFrame)).color,
        tester.element(find.byType(PreviewFrame)).chatColors.tile,
      );
      await disposeTree(tester);
    }
  });

  testWidgets('the strip over a card says what it is, in the colour of its '
      'kind, and the rest does not say it again', (tester) async {
    Future<Color> strip(String name, {String? text, List<int>? ids}) async {
      await pump(tester, ids ?? [2], text: text);
      final header = find.byType(PreviewHeader);
      expect(
        find.descendant(of: header, matching: find.text(name)),
        findsOneWidget,
      );
      expect(find.text(name), findsOneWidget);
      final color = tester
          .widget<Container>(
            find.descendant(of: header, matching: find.byType(Container)).first,
          )
          .color!;
      await disposeTree(tester);
      return color;
    }

    final bug = await strip('Bug #2');
    expect(bug, AppPalette.light.red.withValues(alpha: 0.15));
    final task = await strip('Task #2', text: _link(2, 'task'));
    expect(task, kTaskLight.withValues(alpha: 0.15));
    final grey = ChatStylePalette.tbchatLight.incomingMeta.withValues(
      alpha: 0.15,
    );
    expect(await strip('Story #2', text: _link(2, 'story')), grey);
    expect(await strip('3 tickets', ids: [1, 2, 3]), grey);
    expect(await strip('example.com', text: 'https://www.example.com/a'), grey);
    expect(await strip('YouTube', text: 'https://youtu.be/abc'), grey);
  });

  testWidgets('a click on the strip opens the ticket, as one on its title '
      'does', (tester) async {
    for (final at in ['Bug #2', 'App treo 2']) {
      await pump(tester, [2]);
      await tester.tap(find.text(at));
      final scope = ProviderScope.containerOf(tester.element(find.text(at)));
      expect(scope.read(appNavProvider).openTicketId, 'acc:2');
      await disposeTree(tester);
    }
  });

  testWidgets('a story says its state and whose it is', (tester) async {
    await pump(tester, [], text: _link(1, 'story'));
    expect(find.text('App treo 1'), findsOneWidget);
    expect(find.text('Priority 3'), findsOneWidget);
    expect(find.text('Todo, assigned to you'), findsOneWidget);
    await disposeTree(tester);
    await pump(tester, [], text: _link(2, 'story'));
    expect(find.text('Todo, assigned to Lisa'), findsOneWidget);
    await disposeTree(tester);
  });

  testWidgets('a page or a video is as tall before its preview is there, and '
      'when there is none, as with it', (tester) async {
    for (final (url, title) in [
      ('https://example.com/a', 'A page'),
      ('https://youtu.be/abc', 'A video'),
    ]) {
      final heights = <double>{};
      for (final page in <AsyncValue<LinkPreview?>>[
        const AsyncLoading(),
        const AsyncData(null),
        AsyncData(LinkPreview(url: url, title: title)),
        AsyncData(
          LinkPreview(
            url: url,
            siteName: 'Site',
            title: title * 30,
            description: 'What it is about ' * 20,
          ),
        ),
      ]) {
        await pump(tester, [], text: url, page: page);
        heights.add(tester.getSize(find.byType(PreviewFrame)).height);
        expect(tester.takeException(), isNull);
        await disposeTree(tester);
      }
      expect(heights, hasLength(1), reason: url);
    }
  });

  testWidgets('a ticket takes its room while it loads', (tester) async {
    for (final kind in ['bug', 'story']) {
      double height() => tester.getSize(find.byType(PreviewFrame)).height;
      await pump(tester, [2], kind: kind, loading: true);
      final before = height();
      await disposeTree(tester);
      await pump(tester, [2], kind: kind);
      expect(before, moreOrLessEquals(height(), epsilon: 4), reason: kind);
      await disposeTree(tester);
    }
  });

  testWidgets('a page fits with very large text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2.4;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final page in <AsyncValue<LinkPreview?>>[
      const AsyncLoading(),
      const AsyncData(
        LinkPreview(url: 'u', title: 'A page', description: 'About it'),
      ),
    ]) {
      await pump(tester, [], text: 'https://example.com/a', page: page);
      expect(tester.takeException(), isNull);
      await disposeTree(tester);
    }
  });

  testWidgets('a page without a preview shows its address', (tester) async {
    await pump(tester, [], text: 'https://example.com/a');
    expect(
      find.descendant(
        of: find.byType(PreviewFrame),
        matching: find.text('https://example.com/a'),
      ),
      findsOneWidget,
    );
    await disposeTree(tester);
  });

  testWidgets('different things a message links hang on one another, as wide '
      'as each other', (tester) async {
    await pump(
      tester,
      [],
      width: 900,
      text:
          'https://example.com ${_link(9, 'story')} ${_link(8, 'story')} '
          '${_link(1, 'bug')} ${_link(2, 'bug')}',
    );
    final frames = find.byType(PreviewFrame);
    expect(frames, findsNWidgets(4));
    for (final (i, inside) in [
      TicketFlowList,
      ItemPreviewCard,
      ItemPreviewCard,
      LinkPreviewCard,
    ].indexed) {
      expect(
        find.descendant(of: frames.at(i), matching: find.byType(inside)),
        findsOneWidget,
      );
      expect(
        boxOf(tester, frames.at(i)).borderRadius,
        i == 3
            ? const BorderRadius.vertical(bottom: Radius.circular(8))
            : BorderRadius.zero,
      );
      final rect = tester.getRect(frames.at(i));
      expect(rect.width, 480);
      if (i > 0) {
        expect(
          rect.top - tester.getRect(frames.at(i - 1)).bottom,
          moreOrLessEquals(3),
        );
      }
    }
    await disposeTree(tester);
  });

  ChatMessage said(String gid, String text) => ChatMessage(
    accountId: 'a',
    gid: gid,
    chatGid: 'c1',
    senderId: 1,
    sentAt: DateTime(2026, 10, 13, 13, 42),
    content: MessageContent.text(text),
    isMine: false,
  );

  testWidgets('the next message of the run keeps off the cards, as far as two '
      'senders are from each other at most', (tester) async {
    for (final (look, apart, plain) in [
      (ChatAppearance.tbchat, 12, 4),
      (ChatAppearance.worknexus, 12, 4),
      (ChatAppearance.telegram, 10, 3),
      (ChatAppearance.wechat, 16, 16),
    ]) {
      for (final text in ['https://example.com', 'plain words']) {
        await pump(
          tester,
          [],
          appearance: look,
          body: Consumer(
            builder: (context, ref, _) {
              Widget row(ChatMessage message, {required bool first}) =>
                  MessageListItem(
                    thread: (accountId: 'a', chatGid: 'c1'),
                    item: message,
                    style: ChatStyle.watch(ref, context),
                    users: _users,
                    showSenders: true,
                    firstOfRun: first,
                    lastOfRun: !first,
                  );
              return Column(
                children: [
                  row(said('g1', text), first: true),
                  row(said('g2', 'and'), first: false),
                ],
              );
            },
          ),
        );
        final linked = text.startsWith('http');
        final above = linked
            ? find.byType(PreviewFrame)
            : find.byType(MessageBubbleBox).first;
        expect(
          tester.getTopLeft(find.byType(MessageBubbleBox).last).dy -
              tester.getBottomLeft(above).dy,
          moreOrLessEquals(linked ? apart.toDouble() : plain.toDouble()),
          reason: '${look.name}, $text',
        );
        await disposeTree(tester);
      }
    }
  });

  testWidgets('a thread shows them the same way, and keeps the next reply off '
      'them', (tester) async {
    Widget reply(ChatMessage message, {required bool first}) =>
        ReplyThreadMessage(
          chat: (accountId: 'a', chatGid: 'c1'),
          message: message,
          users: _users,
          rootId: 1,
          firstOfRun: first,
          lastOfRun: !first,
        );
    await pump(
      tester,
      [],
      width: 360,
      body: Column(
        children: [
          reply(said('g1', _link(9, 'story')), first: true),
          reply(said('g2', 'and'), first: false),
        ],
      ),
    );
    final bubbles = find.byType(MessageBubbleBox);
    final card = tester.getRect(find.byType(PreviewFrame));
    expect(
      card.top - tester.getRect(bubbles.first).bottom,
      moreOrLessEquals(3),
    );
    expect(card.left, tester.getRect(bubbles.first).left);
    expect(
      tester.getRect(bubbles.last).top - card.bottom,
      moreOrLessEquals(12),
    );
    await disposeTree(tester);
  });

  testWidgets('the privacy mode fades what the cards say too', (tester) async {
    for (final text in ['https://example.com', _link(9, 'story')]) {
      await pump(tester, [], text: text);
      expect(
        find.descendant(
          of: find.byType(PreviewFrame),
          matching: find.byType(ChatPrivacyFade),
        ),
        findsOneWidget,
      );
      expect(
        find.ancestor(
          of: find.byType(PreviewFrame),
          matching: find.byType(ChatPrivacyFade),
        ),
        findsNothing,
        reason: 'the card itself stays solid',
      );
      await disposeTree(tester);
    }
  });

  testWidgets('a dialog opened from a TBChat card keeps the colours of the '
      'app', (tester) async {
    await pump(tester, [2]);
    final inside = tester.element(inCard(find.byType(TicketStepBar)));
    expect(PreviewInk.of(inside).actionInk, isNot(inside.chatColors.ink));
    unawaited(
      showDialog<void>(
        context: inside,
        builder: (context) {
          expect(PreviewInk.of(context).actionInk, context.chatColors.ink);
          return const SizedBox();
        },
      ),
    );
    await tester.pumpAndSettle();
    await disposeTree(tester);
  });

  testWidgets('the buttons are level with the bubble, not with its card, also '
      'while the card is pointed at', (tester) async {
    await pump(tester, [2]);
    final card = tester.getRect(find.byType(PreviewFrame));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(1, 590));
    await mouse.moveTo(card.bottomLeft + const Offset(20, -4));
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.byType(MessageActionBar)).bottom,
      tester.getRect(find.byType(MessageBubbleBox)).bottom,
    );
    expect(
      tester.getRect(find.byType(ReactionChips)).top,
      greaterThanOrEqualTo(card.bottom),
    );
    await disposeTree(tester);
  });

  testWidgets("a ticket's icon keeps the colour of its kind at every stage", (
    tester,
  ) async {
    for (final (kind, stages, colour) in [
      ('bug', ['active', 'resolved', 'closed'], AppPalette.light.red),
      ('task', ['wait', 'doing', 'done'], kTaskLight),
    ]) {
      for (final at in stages) {
        stage = at;
        for (final ids in [
          [2],
          [2, 3],
        ]) {
          await pump(tester, ids, kind: kind);
          final icons = find.byIcon(ticketKindGlyph(kind));
          expect(icons, findsNWidgets(ids.length));
          for (final icon in tester.widgetList<Icon>(icons)) {
            expect(icon.color, colour, reason: '$kind, $at');
          }
          await disposeTree(tester);
        }
      }
    }
  });

  testWidgets('several tickets share one block, a row each', (tester) async {
    await pump(tester, [1, 2, 2, 3]);
    expect(find.byType(TicketPreviewCard), findsNothing);
    expect(tester.getSize(find.byType(PreviewFrame)).width, 480);
    expect(find.byType(TicketFlowRow), findsNWidgets(3), reason: 'once each');
    expect(find.textContaining('Show'), findsNothing);

    final row = find.byType(TicketFlowRow).first;
    expect(
      find.descendant(of: row, matching: find.text('App treo 1')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: row,
        matching: find.textContaining('You', findRichText: true),
      ),
      findsOneWidget,
    );
    final steps = tester.getSize(
      find.descendant(of: row, matching: find.byType(TicketStepBar)),
    );
    expect(steps, const Size(220, 3));

    await tester.tap(find.text('App treo 3'));
    final scope = ProviderScope.containerOf(tester.element(row));
    expect(scope.read(appNavProvider).openTicketId, 'acc:3');
    await disposeTree(tester);
  });

  testWidgets('after four rows the others wait to be asked for, and stay open '
      'when the message comes back', (tester) async {
    await pump(tester, [1, 2, 3, 4, 5, 6]);
    expect(find.byType(TicketFlowRow), findsNWidgets(4));
    expect(asked, isNot(contains(_link(5, 'bug'))));

    await tester.ensureVisible(find.text('Show 2 more'));
    await tester.tap(find.text('Show 2 more'));
    await tester.pumpAndSettle();
    expect(find.byType(TicketFlowRow), findsNWidgets(6));

    await pump(tester, [1, 2, 3, 4, 5, 6], shown: false);
    expect(find.byType(TicketFlowRow), findsNothing);
    await pump(tester, [1, 2, 3, 4, 5, 6]);
    expect(find.byType(TicketFlowRow), findsNWidgets(6));

    await tester.ensureVisible(find.text('Show less'));
    await tester.tap(find.text('Show less'));
    await tester.pumpAndSettle();
    expect(find.byType(TicketFlowRow), findsNWidgets(4));
    await disposeTree(tester);
  });

  testWidgets('in little room a row leaves out who has it and still fits', (
    tester,
  ) async {
    await pump(tester, [1, 2], width: 340);
    expect(find.textContaining('You', findRichText: true), findsNothing);
    expect(find.textContaining('Lisa', findRichText: true), findsNothing);
    expect(find.text('Resolve'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
    await disposeTree(tester);
  });

  testWidgets("a double click on a row's button does not open the ticket", (
    tester,
  ) async {
    approving = Completer();
    await pump(tester, [1, 2]);
    final action = find.text('Resolve').first;
    await tester.tap(action);
    await tester.pump();
    await tester.tap(action);
    await tester.pump();
    final scope = ProviderScope.containerOf(tester.element(action));
    expect(scope.read(appNavProvider).openTicketId, isNull);
    approving.complete(false);
    await tester.pumpAndSettle();
    await disposeTree(tester);
  });

  testWidgets('a row fits with large text and long numbers', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pump(tester, [123456, 234567], width: 330);
    expect(find.byType(TicketFlowRow), findsNWidgets(2));
    expect(tester.takeException(), isNull);
    await disposeTree(tester);
  });
}
