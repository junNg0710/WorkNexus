import '../../../../shared/board/domain/entities/paged_view_state.dart';

/// How a rarely worked on column first looks on a board: folded while it
/// holds tickets, open once its view has shown it empty or while that view
/// is loading (nothing folds for being empty), and folded while its view
/// waits to be asked for (Closed's, which a folded column never asks for).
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
    if (!view.started && !view.loading) return (folded: true, settled: false);
    final loaded =
        view.started && (view.ids.isEmpty || view.ids.any(shown.contains));
    return (folded: false, settled: loaded);
  }
}
