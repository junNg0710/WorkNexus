import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/features/chat/presentation/widgets/chat_image_stage.dart';
import 'package:work_nexus/l10n/app_localizations.dart';

/// A 1×1 PNG: the tiny preview of a much larger original.
final _preview = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

void main() {
  Future<void> pumpStage(
    WidgetTester tester, {
    Size? originalSize,
    bool loading = false,
    double? progress,
    TransformationController? transform,
    VoidCallback? onPrevious,
    VoidCallback? onNext,
  }) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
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
          body: ChatImageStage(
            transform: transform ?? TransformationController(),
            bytes: _preview,
            originalSize: originalSize,
            turns: 0,
            minScale: 0.25,
            maxScale: 8,
            roomForArrows: false,
            loading: loading,
            progress: progress,
            totalBytes: 400 * 1024,
            failed: false,
            onDoubleTap: () {},
            onPrevious: onPrevious,
            onNext: onNext,
          ),
        ),
      ),
    );
  }

  testWidgets('the preview takes the original\'s size, not its own', (
    tester,
  ) async {
    await pumpStage(tester, originalSize: const Size(818, 724));

    expect(tester.getRect(find.byType(Image)).size, const Size(818, 724));
  });

  testWidgets('a larger original is shrunk to fit, keeping its shape', (
    tester,
  ) async {
    await pumpStage(tester, originalSize: const Size(4000, 2000));

    // On screen, after the FittedBox scales it down.
    final size = tester.getRect(find.byType(Image)).size;
    expect(size.width, lessThan(1400));
    expect(size.width / size.height, closeTo(2, 0.01));
  });

  testWidgets('loading shows how much of the original has arrived', (
    tester,
  ) async {
    await pumpStage(tester, loading: true, progress: 0.5);

    expect(find.text('200 KB / 400 KB'), findsOneWidget);
    final ring = tester.widget<CircularProgressIndicator>(
      find.byType(CircularProgressIndicator),
    );
    expect(ring.value, 0.5);
  });

  group('dragging the picture', () {
    late int next;
    late int previous;
    late TransformationController transform;

    setUp(() {
      next = 0;
      previous = 0;
      transform = TransformationController();
    });
    tearDown(() => transform.dispose());

    Future<void> pumpSwipe(WidgetTester tester, {bool last = false}) =>
        pumpStage(
          tester,
          originalSize: const Size(800, 600),
          transform: transform,
          onPrevious: () => previous++,
          onNext: last ? null : () => next++,
        );

    double pictureX(WidgetTester tester) =>
        tester.getRect(find.byType(Image)).center.dx;

    /// A slow mouse drag, over a second: no fling.
    Future<void> drag(WidgetTester tester, Offset by) async {
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(ChatImageStage)),
        kind: PointerDeviceKind.mouse,
      );
      for (var step = 0; step < 10; step++) {
        await gesture.moveBy(by / 10);
        await tester.pump(const Duration(milliseconds: 100));
      }
      await gesture.up();
    }

    testWidgets('leftwards past a fifth of the width shows the next image', (
      tester,
    ) async {
      await pumpSwipe(tester);
      final rest = pictureX(tester);

      await drag(tester, const Offset(-400, 0));
      await tester.pumpAndSettle();

      expect(next, 1);
      expect(previous, 0);
      // The new one slid in where the old one was.
      expect(pictureX(tester), rest);
    });

    testWidgets('rightwards shows the previous one; a quick fling is enough', (
      tester,
    ) async {
      await pumpSwipe(tester);
      await tester.fling(
        find.byType(Image),
        const Offset(80, 0),
        2000,
        deviceKind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();

      expect(previous, 1);
    });

    testWidgets('a short drag snaps back', (tester) async {
      await pumpSwipe(tester);
      final rest = pictureX(tester);

      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(ChatImageStage)),
        kind: PointerDeviceKind.mouse,
      );
      await gesture.moveBy(const Offset(-20, 0));
      await gesture.moveBy(const Offset(-80, 0));
      await tester.pump();
      // It follows the pointer, sideways only.
      expect(pictureX(tester), rest - 100);
      await tester.pump(const Duration(seconds: 1));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(next, 0);
      expect(pictureX(tester), rest);
    });

    testWidgets('past the last image it gives a little, then snaps back', (
      tester,
    ) async {
      await pumpSwipe(tester, last: true);
      final rest = pictureX(tester);

      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(ChatImageStage)),
        kind: PointerDeviceKind.mouse,
      );
      await gesture.moveBy(const Offset(-20, 0));
      await gesture.moveBy(const Offset(-380, 0));
      await tester.pump();
      expect(pictureX(tester), closeTo(rest - 100, 1));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(next, 0);
      expect(pictureX(tester), rest);
    });

    testWidgets('a drag up or down moves nothing', (tester) async {
      await pumpSwipe(tester);
      final rest = tester.getRect(find.byType(Image));

      await drag(tester, const Offset(0, 300));
      await tester.pumpAndSettle();

      expect(tester.getRect(find.byType(Image)), rest);
      expect(transform.value, Matrix4.identity());
    });

    testWidgets('a trackpad pinch zooms; two fingers sideways do not swipe', (
      tester,
    ) async {
      await pumpSwipe(tester);
      final center = tester.getCenter(find.byType(ChatImageStage));

      final pinch = await tester.createGesture(
        kind: PointerDeviceKind.trackpad,
      );
      await pinch.panZoomStart(center);
      for (var step = 1; step <= 5; step++) {
        await pinch.panZoomUpdate(center, scale: 1 + step * 0.1);
        await tester.pump(const Duration(milliseconds: 50));
      }
      await pinch.panZoomEnd();
      await tester.pumpAndSettle();
      expect(transform.value.getMaxScaleOnAxis(), greaterThan(1));

      transform.value = Matrix4.identity();
      await tester.pump();
      final rest = pictureX(tester);
      final scroll = await tester.createGesture(
        kind: PointerDeviceKind.trackpad,
      );
      await scroll.panZoomStart(center);
      for (var step = 1; step <= 5; step++) {
        await scroll.panZoomUpdate(center, pan: Offset(-100.0 * step, 0));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await scroll.panZoomEnd();
      await tester.pumpAndSettle();

      expect(next, 0);
      expect(previous, 0);
      expect(pictureX(tester), rest);
    });

    testWidgets('zoomed in, a drag pans within the picture\'s edges', (
      tester,
    ) async {
      await pumpSwipe(tester);
      transform.value = Matrix4.diagonal3Values(2, 2, 1);
      await tester.pump();

      await drag(tester, const Offset(-3000, -3000));
      await tester.pumpAndSettle();

      expect(next, 0);
      // Twice the area: it can move by one area's size at most, each way.
      final moved = transform.value.getTranslation();
      expect(moved.x, inInclusiveRange(-1400, 0));
      expect(moved.y, inInclusiveRange(-1000, 0));
      expect(moved.x, lessThan(0));
    });
  });
}
