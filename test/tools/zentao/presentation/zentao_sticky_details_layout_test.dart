import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/tools/zentao/presentation/detail/zentao_sticky_details_layout.dart';

const _viewport = 400.0;
const _heading = 100.0;
const _stickTop = 16.0;
const _stickBottom = 24.0;

/// A heading that scrolls away, then the two columns: a [mainHeight] main
/// column and a [sideHeight] Details column.
Future<ScrollController> _pump(
  WidgetTester tester, {
  double mainHeight = 2000,
  double sideHeight = 200,
  VoidCallback? onSideTap,
}) async {
  final controller = ScrollController();
  addTearDown(controller.dispose);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 800,
            height: _viewport,
            child: LayoutBuilder(
              builder: (context, viewport) => SingleChildScrollView(
                controller: controller,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: _heading),
                    ZenTaoStickyDetailsLayout(
                      sideWidth: 200,
                      gap: 16,
                      viewportHeight: viewport.maxHeight,
                      stickTop: _stickTop,
                      stickBottom: _stickBottom,
                      main: SizedBox(height: mainHeight),
                      side: SingleChildScrollView(
                        primary: false,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: onSideTap,
                          child: SizedBox(
                            key: const ValueKey('side'),
                            height: sideHeight,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  return controller;
}

Rect _side(WidgetTester tester) =>
    tester.getRect(find.byKey(const ValueKey('side')));

void main() {
  testWidgets('scrolls with the page until it reaches the top, then stays', (
    tester,
  ) async {
    final controller = await _pump(tester);
    expect(_side(tester).top, _heading);

    controller.jumpTo(50);
    await tester.pump();
    expect(_side(tester).top, _heading - 50);

    controller.jumpTo(600);
    await tester.pump();
    expect(_side(tester).top, _stickTop);

    // At the end of the page it does not move.
    controller.jumpTo(controller.position.maxScrollExtent);
    await tester.pump();
    expect(_side(tester).top, _stickTop);
  });

  testWidgets('a tap finds the column where it is drawn', (tester) async {
    var taps = 0;
    final controller = await _pump(tester, onSideTap: () => taps++);
    controller.jumpTo(600);
    await tester.pump();

    await tester.tapAt(_side(tester).center);
    expect(taps, 1);
  });

  testWidgets('a column taller than the view is capped and scrolls inside', (
    tester,
  ) async {
    final controller = await _pump(tester, sideHeight: 900);
    controller.jumpTo(600);
    await tester.pump();

    final box = tester.getRect(
      find
          .ancestor(
            of: find.byKey(const ValueKey('side')),
            matching: find.byType(SingleChildScrollView),
          )
          .first,
    );
    expect(box.top, _stickTop);
    expect(box.height, _viewport - _stickTop - _stickBottom);
  });
}
