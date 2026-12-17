import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/shared/board/domain/entities/paged_view_state.dart';
import 'package:work_nexus/tools/zentao/presentation/widgets/zentao_board_lanes.dart';

ZenTaoLane _lane(
  String id, {
  bool folded = false,
  int count = 0,
  bool loaded = true,
  bool loading = false,
  Set<String> ids = const {},
}) => (
  id: id,
  count: count,
  view: PagedViewState(page: loaded ? 1 : 0, loading: loading, ids: ids),
  foldedAtFirst: folded,
);

Widget _harness(
  List<ZenTaoLane> lanes, {
  double width = 800,
  bool ready = true,
  Set<String> shown = const {},
}) => ProviderScope(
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
          look: (scope: 'p1', ready: ready),
          shown: shown,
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
    _lane('a', count: 3),
    _lane('b'),
    _lane('c', count: 1),
    _lane('later', folded: true, count: 2),
    _lane('quiet', folded: true),
  ];

  testWidgets('a rare column starts folded only while it holds tickets; '
      'nothing folds for being empty, and the board scrolls', (tester) async {
    await tester.pumpWidget(_harness(lanes));
    expect(find.text('open'), findsNWidgets(4));
    expect(find.text('folded'), findsOneWidget);
    expect(tester.getSize(find.byKey(const Key('lane-a'))).width, 272);
    expect(tester.getSize(find.byKey(const Key('lane-b'))).width, 272);
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable).first);
    expect(scroll.position.maxScrollExtent, greaterThan(0));
  });

  testWidgets('a rare column keeps its settled look as its view loads', (
    tester,
  ) async {
    await tester.pumpWidget(_harness([_lane('quiet', folded: true)]));
    await tester.pump();
    expect(find.text('open'), findsOneWidget);

    await tester.pumpWidget(_harness([_lane('quiet', folded: true, count: 5)]));
    await tester.pump();
    expect(find.text('open'), findsOneWidget);
  });

  testWidgets('a look from before the board is ready is not kept: tickets '
      'that come next fold it', (tester) async {
    // First frame: the board not ready, its view still loading, nothing yet.
    await tester.pumpWidget(
      _harness([
        _lane('quiet', folded: true, loaded: false, loading: true),
      ], ready: false),
    );
    await tester.pump();
    expect(find.text('open'), findsOneWidget);

    await tester.pumpWidget(_harness([_lane('quiet', folded: true, count: 4)]));
    await tester.pump();
    expect(find.text('folded'), findsOneWidget);
  });

  testWidgets('a page not yet on the board keeps no look: its tickets '
      'fold the column when they show', (tester) async {
    await tester.pumpWidget(
      _harness([
        _lane('quiet', folded: true, ids: {'t1'}),
      ]),
    );
    await tester.pump();
    expect(find.text('open'), findsOneWidget);

    await tester.pumpWidget(
      _harness(
        [
          _lane('quiet', folded: true, count: 1, ids: {'t1'}),
        ],
        shown: {'t1'},
      ),
    );
    await tester.pump();
    expect(find.text('folded'), findsOneWidget);
  });

  testWidgets('an empty rare column whose view waits to be asked starts '
      'open, so opening it loads it', (tester) async {
    await tester.pumpWidget(
      _harness([_lane('quiet', folded: true, loaded: false)]),
    );
    await tester.pump();
    expect(find.text('open'), findsOneWidget);

    // Its first page brings tickets: now it folds, as one holding them does.
    await tester.pumpWidget(
      _harness(
        [
          _lane('quiet', folded: true, count: 2, ids: {'t1'}),
        ],
        shown: {'t1'},
      ),
    );
    await tester.pump();
    expect(find.text('folded'), findsOneWidget);
  });

  testWidgets('any column folds and opens again', (tester) async {
    await tester.pumpWidget(_harness(lanes));
    await tester.ensureVisible(find.byKey(const Key('lane-later')));
    await tester.tap(find.byKey(const Key('lane-later')));
    await tester.pump();
    expect(find.text('open'), findsNWidgets(5));
    await tester.ensureVisible(find.byKey(const Key('lane-a')));
    await tester.tap(find.byKey(const Key('lane-a')));
    await tester.pump();
    expect(find.text('open'), findsNWidgets(4));
  });
}
