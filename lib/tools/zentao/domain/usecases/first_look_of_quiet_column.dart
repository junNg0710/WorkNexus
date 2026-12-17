import '../../../../shared/board/domain/entities/paged_view_state.dart';

/// How a rarely worked on column first looks on a board: folded while it
/// holds tickets, open while it is empty (nothing folds for being empty) —
/// even one whose view waits to be asked for (Bugs' Closed), which opening
/// then loads.
///
/// Its view has loaded once a page came and the board shows what it
/// brought ([shown], the board's ticket ids): a page lands in the database a
/// moment before the board reads it back, and the column is not empty then.
///
/// [settled] says whether that look can be kept for good: the column holds
/// tickets, or its view has loaded. An unsettled look is not kept, so a
/// column does not stay open for having been seen before its tickets came.
class FirstLookOfQuietColumn {
  const FirstLookOfQuietColumn();

  ({bool folded, bool settled}) call({
    required int count,
    required PagedViewState view,
    required Set<String> shown,
  }) {
    if (count > 0) return (folded: true, settled: true);
    final loaded =
        view.started && (view.ids.isEmpty || view.ids.any(shown.contains));
    return (folded: false, settled: loaded);
  }
}
