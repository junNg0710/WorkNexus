import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/core/widgets/markdown_text.dart';

void main() {
  final theme = buildAppTheme(
    variant: AppThemeVariant.light,
    surface: SurfaceStyle.outline,
    density: AppDensity.comfortable,
  );

  Future<MouseCursor?> cursorOverLink(
    WidgetTester tester, {
    void Function(String url)? onLinkTap,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Scaffold(
          body: MarkdownText(
            'see [the docs](https://example.com) here',
            onLinkTap: onLinkTap,
          ),
        ),
      ),
    );
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(find.text('the docs')));
    await tester.pump();
    return RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1);
  }

  testWidgets('a tappable markdown link shows the hand cursor', (tester) async {
    final cursor = await cursorOverLink(tester, onLinkTap: (_) {});
    expect(cursor, SystemMouseCursors.click);
  });

  testWidgets('a link with no tap handler still opens in the browser', (
    tester,
  ) async {
    // Without a handler the link falls back to opening externally, so it is
    // still tappable.
    final cursor = await cursorOverLink(tester);
    expect(cursor, SystemMouseCursors.click);
  });

  testWidgets('a plain link (a chat mention) is bold text with no chip', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Scaffold(
          body: MarkdownText(
            'hi [@Thanh](@#12) there',
            onLinkTap: (_) {},
            isPlainLink: (url) => url.startsWith('@#'),
          ),
        ),
      ),
    );

    final mention = find.text('@Thanh');
    final style = tester.widget<Text>(mention).style;
    expect(style?.fontWeight, FontWeight.w600);
    expect(style?.decoration, TextDecoration.none);
    expect(
      find.ancestor(
        of: mention,
        matching: find.byWidgetPredicate(
          (w) =>
              w is Container &&
              switch (w.decoration) {
                BoxDecoration(:final color) => color != null,
                _ => false,
              },
        ),
      ),
      findsNothing,
    );
  });

  testWidgets('a link inside a selection area still opens on tap', (
    tester,
  ) async {
    String? opened;
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Scaffold(
          body: SelectionArea(
            child: MarkdownText(
              'see [the docs](https://example.com) here',
              onLinkTap: (url) => opened = url,
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('the docs'));
    await tester.pumpAndSettle();

    expect(opened, 'https://example.com');
  });

  testWidgets('a link whose text holds escaped brackets opens its address', (
    tester,
  ) async {
    String? opened;
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Scaffold(
          body: MarkdownText(
            r'- [Bug #7745 · \[Discovery\] fails](https://z.dev/b.html)',
            onLinkTap: (url) => opened = url,
          ),
        ),
      ),
    );

    await tester.tap(find.text('Bug #7745 · [Discovery] fails'));
    await tester.pumpAndSettle();

    expect(opened, 'https://z.dev/b.html');
  });

  testWidgets('a link and a mention in a selection area show the hand', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Scaffold(
          body: SelectionArea(
            child: MarkdownText(
              '**hi** [the docs](https://example.com) [@Thanh](@#40)',
              onLinkTap: (_) {},
              isPlainLink: (url) => url.startsWith('@#'),
            ),
          ),
        ),
      ),
    );
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);

    for (final label in ['the docs', '@Thanh']) {
      await mouse.moveTo(tester.getCenter(find.text(label)));
      await tester.pump();
      expect(
        RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1),
        SystemMouseCursors.click,
        reason: label,
      );
    }
  });
}
