import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/tools/zentao/presentation/widgets/zentao_board_lanes.dart';

Widget _harness(List<String> lanes, {double width = 800}) => ProviderScope(
  child: MaterialApp(
    theme: buildAppTheme(
      variant: AppThemeVariant.light,
      surface: SurfaceStyle.outline,
      density: AppDensity.comfortable,
    ),
    home: Scaffold(
      body: SizedBox(
        width: width,
        height: 400,
        child: ZenTaoBoardLanes(
          lanes: lanes,
          lane:
              (
                context,
                id, {
                required width,
                required folded,
                required onFold,
              }) => GestureDetector(
                key: Key('lane-$id'),
                onTap: onFold,
                child: SizedBox(
                  width: folded ? 44 : width,
                  child: Text(folded ? 'folded' : 'open'),
                ),
              ),
        ),
      ),
    ),
  ),
);

void main() {
  // Done and closed statuses among them: none starts folded.
  const lanes = ['bug:active', 'bug:resolved', 'bug:postponed', 'bug:closed'];

  testWidgets('every column starts open, and the board scrolls', (
    tester,
  ) async {
    await tester.pumpWidget(_harness(lanes));
    expect(find.text('open'), findsNWidgets(4));
    expect(find.text('folded'), findsNothing);
    expect(tester.getSize(find.byKey(const Key('lane-bug:closed'))).width, 272);
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable).first);
    expect(scroll.position.maxScrollExtent, greaterThan(0));
  });

  testWidgets('a column folded by hand stays folded until opened again', (
    tester,
  ) async {
    await tester.pumpWidget(_harness(lanes));
    await tester.ensureVisible(find.byKey(const Key('lane-bug:closed')));
    await tester.tap(find.byKey(const Key('lane-bug:closed')));
    await tester.pump();
    expect(find.text('folded'), findsOneWidget);

    // The board rebuilds (its tickets change): the fold stays.
    await tester.pumpWidget(_harness(lanes));
    expect(find.text('folded'), findsOneWidget);

    await tester.tap(find.byKey(const Key('lane-bug:closed')));
    await tester.pump();
    expect(find.text('open'), findsNWidgets(4));
  });
}
