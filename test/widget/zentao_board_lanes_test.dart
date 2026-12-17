import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/shared/board/domain/entities/paged_view_state.dart';
import 'package:work_nexus/tools/zentao/presentation/widgets/zentao_board_lanes.dart';

ZenTaoLane _lane(String id, {bool folded = false, int? total}) => (
  id: id,
  stream: total == null
      ? const PagedViewState()
      : PagedViewState(page: 1, total: total, hasMore: false),
  foldedAtFirst: folded,
);

Widget _harness(List<ZenTaoLane> lanes, {double width = 800}) => ProviderScope(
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
                lane, {
                required width,
                required folded,
                required onFold,
              }) => GestureDetector(
                key: Key('lane-${lane.id}'),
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
  final lanes = [
    _lane('a', total: 3),
    _lane('b'),
    _lane('c', total: 1),
    _lane('later', folded: true),
    _lane('empty', total: 0),
  ];

  testWidgets('rare and empty columns start folded; the rest keep their width '
      'and the board scrolls', (tester) async {
    await tester.pumpWidget(_harness(lanes));
    expect(find.text('open'), findsNWidgets(3));
    expect(find.text('folded'), findsNWidgets(2));
    expect(tester.getSize(find.byKey(const Key('lane-a'))).width, 272);
    expect(tester.getSize(find.byKey(const Key('lane-b'))).width, 272);
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable).first);
    expect(scroll.position.maxScrollExtent, greaterThan(0));
  });

  testWidgets('a column not loaded yet is not taken for empty', (tester) async {
    await tester.pumpWidget(_harness([_lane('b')]));
    expect(find.text('open'), findsOneWidget);
  });

  testWidgets('any column folds and opens again', (tester) async {
    await tester.pumpWidget(_harness(lanes));
    await tester.ensureVisible(find.byKey(const Key('lane-later')));
    await tester.tap(find.byKey(const Key('lane-later')));
    await tester.pump();
    expect(find.text('open'), findsNWidgets(4));
    await tester.ensureVisible(find.byKey(const Key('lane-a')));
    await tester.tap(find.byKey(const Key('lane-a')));
    await tester.pump();
    expect(find.text('open'), findsNWidgets(3));
  });
}
