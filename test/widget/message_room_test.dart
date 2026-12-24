import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/features/chat/presentation/widgets/message_action_bar.dart';
import 'package:work_nexus/features/chat/presentation/widgets/message_hover_actions.dart';
import 'package:work_nexus/features/chat/presentation/widgets/message_overhang.dart';
import 'package:work_nexus/features/chat/presentation/widgets/message_room.dart';
import 'package:work_nexus/l10n/app_localizations.dart';

/// Two messages in a chat [width] wide, laid out as the chat does: newest at
/// the bottom of a list that grows upwards.
Future<List<String>> _pump(
  WidgetTester tester, {
  required double width,
  bool own = false,
  double message = 300,
}) async {
  final ran = <String>[];
  Widget row(String name) => Align(
    alignment: own ? Alignment.centerRight : Alignment.centerLeft,
    child: MessageHoverActions(
      alignEnd: own,
      buttons: 2,
      onLike: () => ran.add('Like $name'),
      actions: [
        for (final action in ['Reply', 'Thread', 'Copy'])
          (
            icon: Icons.reply,
            tooltip: '$action $name',
            destructive: false,
            onTap: () => ran.add('$action $name'),
          ),
      ],
      child: SizedBox(
        key: Key(name),
        width: message,
        height: 40,
        child: const ColoredBox(color: Colors.grey),
      ),
    ),
  );
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppL10n.localizationsDelegates,
      supportedLocales: AppL10n.supportedLocales,
      theme: buildAppTheme(
        variant: AppThemeVariant.light,
        surface: SurfaceStyle.outline,
        density: AppDensity.comfortable,
      ),
      home: Center(
        child: SizedBox(
          width: width,
          height: 400,
          child: Material(
            child: MessageRoomScope(
              child: CustomScrollView(
                reverse: true,
                slivers: [
                  SliverOverhangs(
                    sliver: SliverList.list(children: [row('new'), row('old')]),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
  return ran;
}

Future<TestGesture> _point(WidgetTester tester, Offset at) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: Offset.zero);
  await mouse.moveTo(at);
  await tester.pumpAndSettle();
  return mouse;
}

void main() {
  for (final own in [false, true]) {
    final whose = own ? 'an own message' : 'a message';

    testWidgets('narrow: the buttons of $whose hang over its lower corner and '
        'work down to their last pixel', (tester) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final ran = await _pump(tester, width: 500, own: own);
      final old = tester.getRect(find.byKey(const Key('old')));
      final mouse = await _point(tester, old.center);

      final bar = tester.getRect(find.byType(MessageActionBar));
      expect(bar.bottom, old.bottom + 16);
      expect(own ? bar.left : bar.right, own ? old.left : old.right);

      // Over the newer message, and still the older one's.
      final reply = tester.getRect(find.byTooltip('Reply old'));
      final edge = Offset(reply.center.dx, reply.bottom - 1);
      expect(edge.dy, greaterThan(old.bottom));
      await mouse.moveTo(edge);
      await tester.pumpAndSettle();
      expect(find.byTooltip('Reply old'), findsOneWidget);
      expect(find.byTooltip('Reply new'), findsNothing);
      await mouse.down(edge);
      await mouse.up();
      expect(ran, ['Reply old']);

      await mouse.moveTo(const Offset(2, 2));
      await tester.pumpAndSettle();
      expect(find.byType(MessageActionBar), findsNothing);
    });

    testWidgets('narrow: those of a short one start at its edge instead of '
        'leaving the chat', (tester) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final ran = await _pump(tester, width: 500, own: own, message: 40);
      final old = tester.getRect(find.byKey(const Key('old')));
      final mouse = await _point(tester, old.center);
      final bar = tester.getRect(find.byType(MessageActionBar));
      expect(own ? bar.right : bar.left, own ? old.right : old.left);
      final far = own ? 'Like' : 'More';
      final button = tester.getRect(find.byTooltip(far).first);
      await mouse.moveTo(Offset(button.center.dx, button.bottom - 1));
      await tester.pumpAndSettle();
      expect(find.byType(MessageActionBar), findsOneWidget);
      if (own) {
        await mouse.down(Offset(button.center.dx, button.bottom - 1));
        await mouse.up();
        expect(ran, ['Like old']);
      }
    });
  }

  for (final width in [640.0, 900.0]) {
    testWidgets('$width: the buttons stand beside the message', (tester) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await _pump(tester, width: width);
      await _point(tester, tester.getCenter(find.byKey(const Key('old'))));
      final old = tester.getRect(find.byKey(const Key('old')));
      final bar = tester.getRect(find.byType(MessageActionBar));
      expect(bar.left - old.right, inInclusiveRange(1, 12));
      expect(bar.bottom, old.bottom);
    });
  }

  for (final narrow in [false, true]) {
    testWidgets('what belongs under a message shows its buttons too, level '
        'with the message and over that${narrow ? ' in a narrow chat' : ''}', (
      tester,
    ) async {
      var tapped = 0;
      await tester.pumpWidget(
        _app(
          SizedBox(
            width: narrow ? 500 : 700,
            height: 400,
            child: MessageRoomScope(
              child: CustomScrollView(
                slivers: [
                  SliverOverhangs(
                    sliver: SliverList.list(
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: MessageHoverActions(
                            alignEnd: false,
                            actions: [
                              (
                                icon: Icons.reply,
                                tooltip: 'Reply',
                                destructive: false,
                                onTap: () => tapped++,
                              ),
                            ],
                            below: [
                              GestureDetector(
                                onTap: () => fail('the card took the tap'),
                                child: const SizedBox(
                                  key: Key('below'),
                                  width: 320,
                                  height: 100,
                                  child: ColoredBox(color: Colors.white),
                                ),
                              ),
                            ],
                            child: const SizedBox(
                              key: Key('m'),
                              width: 300,
                              height: 40,
                              child: ColoredBox(color: Colors.grey),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      final below = tester.getRect(find.byKey(const Key('below')));
      final mouse = await _point(
        tester,
        below.bottomLeft + const Offset(10, -10),
      );
      final message = tester.getRect(find.byKey(const Key('m')));
      final bar = tester.getRect(find.byType(MessageActionBar));
      expect(bar.bottom, message.bottom + (narrow ? 16 : 0));
      expect(bar.bottom, lessThan(below.bottom));
      final at = tester.getRect(find.byTooltip('Reply'));
      final edge = Offset(at.center.dx, at.bottom - 1);
      await mouse.moveTo(edge);
      await tester.pumpAndSettle();
      await mouse.down(edge);
      await mouse.up();
      expect(tapped, 1);
    });
  }

  testWidgets('the buttons of a long message stay in view when a row below it '
      'goes', (tester) async {
    final typing = ValueNotifier<double>(40);
    addTearDown(typing.dispose);
    final controller = ScrollController(initialScrollOffset: 100);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _app(
        SizedBox(
          width: 640,
          height: 400,
          child: MessageRoomScope(
            child: ListView(
              reverse: true,
              controller: controller,
              children: [
                ValueListenableBuilder(
                  valueListenable: typing,
                  builder: (_, height, _) => SizedBox(height: height),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: MessageHoverActions(
                    alignEnd: false,
                    actions: [_action('Reply')],
                    child: const SizedBox(
                      width: 300,
                      height: 900,
                      child: ColoredBox(color: Colors.grey),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final view = tester.getRect(find.byType(ListView));
    await _point(tester, view.centerLeft + const Offset(50, 0));
    Rect bar() => tester.getRect(find.byType(MessageActionBar));
    expect(bar().bottom, view.bottom - 8);
    typing.value = 0;
    await tester.pumpAndSettle();
    expect(bar().bottom, view.bottom - 8);
  });

  testWidgets('a message that can no longer be acted on drops its '
      'buttons', (tester) async {
    final gone = ValueNotifier(false);
    addTearDown(gone.dispose);
    await tester.pumpWidget(
      _app(
        ValueListenableBuilder(
          valueListenable: gone,
          builder: (_, gone, _) => MessageHoverActions(
            alignEnd: false,
            actions: [if (!gone) _action('Reply')],
            child: const SizedBox(key: Key('m'), width: 300, height: 40),
          ),
        ),
      ),
    );
    await _point(tester, tester.getCenter(find.byType(MessageHoverActions)));
    expect(find.byType(MessageActionBar), findsOneWidget);
    gone.value = true;
    await tester.pumpAndSettle();
    expect(find.byType(MessageActionBar), findsNothing);
  });

  testWidgets('without animations the buttons still come and go', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        MediaQuery(
          data: const MediaQueryData(
            disableAnimations: true,
            size: Size(800, 600),
          ),
          child: MessageHoverActions(
            alignEnd: false,
            actions: [_action('Reply')],
            child: const SizedBox(width: 300, height: 40),
          ),
        ),
      ),
    );
    final mouse = await _point(
      tester,
      tester.getCenter(find.byType(MessageHoverActions)),
    );
    expect(find.byType(MessageActionBar), findsOneWidget);
    await mouse.moveTo(Offset.zero);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(MessageActionBar), findsNothing);
  });

  testWidgets('a message with nothing to do but a button of its own shows it', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const MessageHoverActions(
          alignEnd: false,
          bar: false,
          beside: Text('View'),
          actions: [],
          child: SizedBox(width: 300, height: 40),
        ),
      ),
    );
    await _point(tester, tester.getCenter(find.byType(MessageHoverActions)));
    expect(find.text('View'), findsOneWidget);
  });
}

MessageAction _action(String name) =>
    (icon: Icons.reply, tooltip: name, destructive: false, onTap: () {});

Widget _app(Widget child) => MaterialApp(
  localizationsDelegates: AppL10n.localizationsDelegates,
  supportedLocales: AppL10n.supportedLocales,
  theme: buildAppTheme(
    variant: AppThemeVariant.light,
    surface: SurfaceStyle.outline,
    density: AppDensity.comfortable,
  ),
  home: Scaffold(body: Center(child: child)),
);
