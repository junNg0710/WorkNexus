import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/settings/app_settings.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/shared/detail/presentation/widgets/detail_region_card.dart';
import 'package:work_nexus/shared/detail/presentation/widgets/detail_scroll_body.dart';

void main() {
  Future<void> pump(
    WidgetTester tester,
    DetailLayout layout, {
    double width = 1200,
    Widget activity = const Text('activity-thread'),
  }) async {
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(
          variant: AppThemeVariant.light,
          surface: SurfaceStyle.outline,
          density: AppDensity.comfortable,
        ),
        home: Scaffold(
          body: DetailScrollBody(
            layout: layout,
            content: const Text('content-body'),
            sidebar: const Text('sidebar-meta'),
            panels: const [Text('merge-panel')],
            activity: activity,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('two pane places the sidebar beside the content', (tester) async {
    await pump(tester, DetailLayout.twoPane);

    final content = tester.getRect(find.text('content-body'));
    final sidebar = tester.getRect(find.text('sidebar-meta'));

    // Sidebar sits to the right of the content, roughly on the same row.
    expect(sidebar.left, greaterThan(content.right));
    // Activity closes the main column, under the content.
    final activity = tester.getRect(find.text('activity-thread'));
    expect(activity.top, greaterThan(content.top));
    expect(activity.right, lessThan(sidebar.left));
    expect(tester.takeException(), isNull);
  });

  testWidgets('content and activity each sit in a region card', (tester) async {
    await pump(tester, DetailLayout.twoPane);

    for (final text in ['content-body', 'activity-thread']) {
      expect(
        find.ancestor(
          of: find.text(text),
          matching: find.byType(DetailRegionCard),
        ),
        findsOneWidget,
        reason: text,
      );
    }
    expect(
      find.ancestor(
        of: find.text('sidebar-meta'),
        matching: find.byType(DetailRegionCard),
      ),
      findsNothing,
    );
  });

  testWidgets('document stacks the sidebar below a width-capped column', (
    tester,
  ) async {
    await pump(tester, DetailLayout.document);

    final content = tester.getRect(find.text('content-body'));
    final sidebar = tester.getRect(find.text('sidebar-meta'));

    // Sidebar drops below the content in the single reading column, lined
    // up with the content's region card (the sidebar brings its own cards).
    expect(sidebar.top, greaterThan(content.top));
    final contentCard = tester.getRect(
      find.ancestor(
        of: find.text('content-body'),
        matching: find.byType(DetailRegionCard),
      ),
    );
    expect(sidebar.left, closeTo(contentCard.left, 1));
    // Metadata precedes the activity thread rather than trailing the composer.
    final activity = tester.getRect(find.text('activity-thread'));
    expect(activity.top, greaterThan(sidebar.top));

    // The reading column is capped, not stretched across the 1200px viewport.
    final column = tester.getSize(
      find
          .ancestor(
            of: find.text('content-body'),
            matching: find.byType(ConstrainedBox),
          )
          .first,
    );
    expect(column.width, lessThanOrEqualTo(kDetailDocMaxWidth));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a panel sits between the content and the activity', (
    tester,
  ) async {
    await pump(tester, DetailLayout.twoPane);
    final panel = tester.getRect(find.text('merge-panel'));
    expect(
      panel.top,
      greaterThan(tester.getRect(find.text('content-body')).bottom),
    );
    expect(
      panel.bottom,
      lessThan(tester.getRect(find.text('activity-thread')).top),
    );
  });

  testWidgets('a narrow two pane stacks, keeping a half-written comment', (
    tester,
  ) async {
    const field = Material(child: TextField());
    await pump(tester, DetailLayout.twoPane, activity: field);
    await tester.enterText(find.byType(TextField), 'draft');

    await pump(tester, DetailLayout.twoPane, width: 600, activity: field);
    final content = tester.getRect(find.text('content-body'));
    final sidebar = tester.getRect(find.text('sidebar-meta'));
    expect(sidebar.top, greaterThan(content.bottom));
    expect(find.text('draft'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
