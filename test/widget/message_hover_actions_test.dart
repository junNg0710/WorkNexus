import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/features/chat/presentation/widgets/message_action_bar.dart';
import 'package:work_nexus/features/chat/presentation/widgets/message_hover_actions.dart';
import 'package:work_nexus/l10n/app_localizations.dart';

void main() {
  /// A message [height] tall under [above], in a list 400 tall.
  Future<List<String>> pump(
    WidgetTester tester, {
    required double height,
    double above = 0,
    ScrollController? controller,
  }) async {
    final ran = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppL10n.localizationsDelegates,
        supportedLocales: AppL10n.supportedLocales,
        theme: buildAppTheme(
          variant: AppThemeVariant.light,
          surface: SurfaceStyle.outline,
          density: AppDensity.comfortable,
        ),
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              height: 400,
              child: ListView(
                controller: controller,
                children: [
                  SizedBox(height: above),
                  Align(
                    alignment: Alignment.topLeft,
                    child: MessageHoverActions(
                      alignEnd: false,
                      actions: [
                        (
                          icon: Icons.reply,
                          tooltip: 'Reply',
                          destructive: false,
                          onTap: () => ran.add('Reply'),
                        ),
                      ],
                      child: SizedBox(
                        key: const Key('message'),
                        width: 200,
                        height: height,
                        child: const ColoredBox(color: Colors.grey),
                      ),
                    ),
                  ),
                  const SizedBox(height: 900),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(700, 590));
    await mouse.moveTo(Offset(100, above + 10));
    await tester.pumpAndSettle();
    return ran;
  }

  Rect bar(WidgetTester tester) =>
      tester.getRect(find.byType(MessageActionBar));

  testWidgets('the buttons stand at the bottom of the message', (tester) async {
    final ran = await pump(tester, height: 120, above: 50);
    final message = tester.getRect(find.byKey(const Key('message')));
    expect(bar(tester).bottom, message.bottom);
    expect(bar(tester).left, greaterThan(message.right));

    await tester.tap(find.byTooltip('Reply'));
    expect(ran, ['Reply']);
  });

  testWidgets('beside a message that goes on below the view they stay in '
      'reach, down to its end', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    final ran = await pump(tester, height: 700, controller: controller);
    expect(bar(tester).bottom, lessThan(400));
    expect(bar(tester).bottom, greaterThan(380));
    await tester.tap(find.byTooltip('Reply'));
    expect(ran, ['Reply']);

    // They keep their place as the message scrolls by, then leave with it.
    controller.jumpTo(200);
    await tester.pump();
    expect(bar(tester).bottom, greaterThan(380));
    controller.jumpTo(450);
    await tester.pump();
    expect(
      bar(tester).bottom,
      tester.getRect(find.byKey(const Key('message'))).bottom,
    );
  });
}
