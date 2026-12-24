import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/features/chat/domain/usecases/describe_merge_request_change.dart';
import 'package:work_nexus/features/chat/presentation/widgets/merge_request_change_parts.dart';
import 'package:work_nexus/features/chat/presentation/widgets/merge_request_rows.dart';
import 'package:work_nexus/l10n/app_localizations.dart';

const MergeRequestChange _full = (
  source: 'fix/viewer-leak',
  target: 'develop',
  files: 4,
  additions: 128,
  deletions: 37,
  flag: null,
  approvals: (given: 1, required: 2, done: false),
);

const MergeRequestChange _empty = (
  source: null,
  target: null,
  files: null,
  additions: null,
  deletions: null,
  flag: null,
  approvals: null,
);

void main() {
  Future<void> pump(
    WidgetTester tester,
    MergeRequestChange change, {
    double width = 420,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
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
              width: width,
              child: MergeRequestRows(change: change),
            ),
          ),
        ),
      ),
    );
  }

  Color textColor(WidgetTester tester, String text) =>
      tester.widget<Text>(find.text(text)).style!.color!;

  testWidgets('says the branches, the size of the change and its approvals', (
    tester,
  ) async {
    await pump(tester, _full);
    expect(find.text('fix/viewer-leak'), findsOneWidget);
    expect(find.text('develop'), findsOneWidget);
    expect(find.bySemanticsLabel('into'), findsOneWidget);
    expect(find.text('4 files'), findsOneWidget);
    expect(find.text('+128'), findsOneWidget);
    expect(
      find.text(
        '\u2212'
        '37',
      ),
      findsOneWidget,
    );
    expect(find.text('1 of 2 approvals'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => w is Tooltip && w.message == '128 lines added, 37 removed',
      ),
      findsOneWidget,
    );
    // Both rows are as tall as the loading card keeps room for.
    expect(
      tester.getSize(find.byType(MergeRequestRows)).height,
      MergeRequestRows.heightOf(tester.element(find.byType(MergeRequestRows))),
    );
  });

  testWidgets('added lines are green, removed red, and so are the cells', (
    tester,
  ) async {
    await pump(tester, _full);
    final green = textColor(tester, '+128');
    final red = textColor(
      tester,
      '\u2212'
      '37',
    );
    expect(green.g, greaterThan(green.r));
    expect(red.r, greaterThan(red.g));
    final cells = tester
        .widgetList<DecoratedBox>(
          find.descendant(
            of: find.byType(MergeRequestChangeBar),
            matching: find.byType(DecoratedBox),
          ),
        )
        .map((b) => (b.decoration as BoxDecoration).color)
        .toList();
    expect(cells, [green, green, green, green, red]);
  });

  testWidgets('every approval state', (tester) async {
    final success = AppPalette.light.green;
    for (final (approvals, label, done) in [
      ((given: 1, required: 2, done: false), '1 of 2 approvals', false),
      ((given: 1, required: 1, done: true), 'Approved', true),
      ((given: 2, required: 2, done: true), '2 of 2 approved', true),
      ((given: 3, required: null, done: true), '3 approvals', true),
      ((given: 1, required: null, done: true), '1 approval', true),
    ]) {
      await pump(tester, (
        source: null,
        target: null,
        files: null,
        additions: null,
        deletions: null,
        flag: null,
        approvals: approvals,
      ));
      expect(find.text(label), findsOneWidget);
      final color = textColor(tester, label);
      expect(color == success || color.g > color.r * 1.2, done, reason: label);
    }
  });

  testWidgets('a conflict in red and a draft quietly, before the approvals', (
    tester,
  ) async {
    for (final (flag, label) in [
      (MergeRequestFlag.conflicts, 'Conflicts'),
      (MergeRequestFlag.draft, 'Draft'),
    ]) {
      await pump(tester, (
        source: null,
        target: null,
        files: 2,
        additions: null,
        deletions: null,
        flag: flag,
        approvals: (given: 0, required: 1, done: false),
      ));
      expect(find.text(label), findsOneWidget);
      expect(
        tester.getTopLeft(find.text(label)).dx,
        lessThan(tester.getTopLeft(find.text('0 of 1 approvals')).dx),
      );
      final color = textColor(tester, label);
      if (flag == MergeRequestFlag.conflicts) {
        expect(color.r, greaterThan(color.g * 1.5));
      } else {
        expect(color, textColor(tester, '2 files'));
      }
    }
  });

  testWidgets('leaves out what was not reported', (tester) async {
    await pump(tester, (
      source: 'feature/a',
      target: null,
      files: null,
      additions: 12,
      deletions: null,
      flag: null,
      approvals: null,
    ));
    expect(find.text('feature/a'), findsOneWidget);
    expect(find.bySemanticsLabel('into'), findsNothing);
    expect(find.textContaining('files'), findsNothing);
    expect(find.text('+12'), findsOneWidget);
    expect(find.byType(MergeRequestChangeBar), findsNothing);
    expect(find.byType(Tooltip), findsOneWidget, reason: 'the branch only');
    expect(find.byType(MergeRequestApprovalsLabel), findsNothing);

    await pump(tester, _empty);
    expect(tester.getSize(find.byType(MergeRequestRows)).height, 0);
  });

  testWidgets('no bar when nothing changed', (tester) async {
    await pump(tester, (
      source: null,
      target: null,
      files: 0,
      additions: 0,
      deletions: 0,
      flag: null,
      approvals: null,
    ));
    expect(find.text('+0'), findsOneWidget);
    expect(find.byType(MergeRequestChangeBar), findsNothing);
  });

  testWidgets('a long source branch and the approvals give way in a narrow '
      'card; the numbers do not', (tester) async {
    // The test font draws every character 12 px wide, wider than the app's.
    await pump(tester, (
      source: 'feature/${'very-long-branch-name-' * 6}',
      target: 'release/4.8',
      files: 12,
      additions: 1867,
      deletions: 106,
      flag: MergeRequestFlag.conflicts,
      approvals: (given: 1, required: 2, done: false),
    ), width: 360);
    expect(tester.takeException(), isNull);
    expect(find.text('release/4.8'), findsOneWidget);
    for (final whole in [
      '12 files',
      '+1867',
      '\u2212'
          '106',
    ]) {
      final text = tester.renderObject<RenderParagraph>(find.text(whole));
      expect(text.didExceedMaxLines, isFalse, reason: whole);
    }
    final source = tester.renderObject<RenderParagraph>(
      find.textContaining('very-long'),
    );
    expect(source.didExceedMaxLines, isTrue);
  });
}
