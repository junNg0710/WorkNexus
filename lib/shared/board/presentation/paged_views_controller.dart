import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/domain/adapters/provider_adapter.dart';
import '../../../core/error/failure.dart';
import '../../../core/error/result.dart';
import '../../../core/util/cancel_signal.dart';
import '../domain/entities/paged_view_state.dart';
import '../domain/usecases/apply_view_pages.dart';
import '../domain/usecases/plan_view_load.dart';
import '../domain/value_objects/paging_policy.dart';
import 'providers/filter_providers.dart';

/// A board whose columns each page their own server view [V], loading further
/// pages as a column scrolls to its end. Subclasses say how a page is fetched
/// ([fetchPage], which also stores it locally — the board reads the tickets
/// from the database and keeps the ids loaded here); this class orchestrates:
/// [PlanViewLoad] picks the pages, [ApplyViewPages] folds them in.
///
/// Every rebuild (another product/execution, a new order) starts the views
/// over and cancels the previous one's requests in flight; [refresh] loads
/// them over while what they loaded stays shown. Either way the opening
/// views' first pages land together, as one change to the board.
abstract class PagedViewsController<V>
    extends Notifier<Map<V, PagedViewState>> {
  /// Bumped on every rebuild and refresh so a page that still arrives for
  /// the previous board is dropped.
  int _generation = 0;
  CancelSignal _cancel = CancelSignal();

  /// The views loaded as soon as the board opens, and again on a refresh.
  List<V> _opening = const [];

  /// Views whose refresh failed: a retry loads them over from page 1, as the
  /// pages they hold are the ones from before.
  final _failedRefresh = <V>{};

  /// One [page] of [view], [limit] tickets per page.
  @protected
  Future<Result<ViewPage>> fetchPage(
    V view, {
    required int page,
    required int limit,
    required CancelSignal cancel,
  });

  /// Called once the opening views' first pages are in (the board opening, a
  /// refresh), with [state] holding them: what a subclass checks the stored
  /// tickets against.
  @protected
  void reloaded() {}

  /// Starts [views] over, loading the first page of each of [opening] at once;
  /// called from [build]. [finished]: there is nothing to page (no product or
  /// execution picked), so the views open as having no more — no footer asks
  /// for a page that could only fail.
  @protected
  Map<V, PagedViewState> open({
    required Iterable<V> views,
    Iterable<V> opening = const [],
    bool finished = false,
  }) {
    _generation++;
    final cancel = _cancel = CancelSignal();
    ref.onDispose(cancel.cancel);
    _failedRefresh.clear();
    final first = _opening = opening.toList();
    final generation = _generation;
    if (first.isNotEmpty) {
      Future.microtask(() {
        // Another rebuild since schedules its own.
        if (generation == _generation) _reload(first);
      });
    }
    return {
      for (final view in views)
        view: finished
            ? const PagedViewState(hasMore: false)
            : const PagedViewState(),
    };
  }

  /// Loads the views over from their first page: the opening ones, and any
  /// other a column has started or is loading (Closed on the All tab). What
  /// they loaded stays shown until every first page is in; then they change
  /// together, so the board moves only the cards that really changed, once.
  /// A view whose page fails keeps what it had, with the failure to retry.
  Future<void> refresh() {
    if (_opening.isEmpty) return Future.value();
    // Pages still loading belong to what is being replaced: their views are
    // loaded over with the rest, so none stays loading.
    _generation++;
    _cancel.cancel();
    final cancel = _cancel = CancelSignal();
    ref.onDispose(cancel.cancel);
    return _reload([
      for (final MapEntry(:key, :value) in state.entries)
        if (_opening.contains(key) || value.started || value.loading) key,
    ]);
  }

  /// Fetches the first page of each of [views] side by side and folds them
  /// in as one change: each view then holds only its first page.
  Future<void> _reload(List<V> views) async {
    final generation = _generation;
    final cancel = _cancel;
    state = {
      ...state,
      for (final view in views)
        if (state[view] case final s?)
          view: s.copyWith(loading: true, refreshing: true, failure: null),
    };
    final pages = await Future.wait([
      for (final view in views) _fetch(view, page: 1, cancel: cancel),
    ]);
    if (!ref.mounted || cancel.isCancelled || generation != _generation) {
      return;
    }
    final next = {...state};
    for (final (i, view) in views.indexed) {
      final before = next[view];
      if (before == null) continue;
      switch (pages[i]) {
        case Ok():
          _failedRefresh.remove(view);
          next[view] = const ApplyViewPages()(
            ViewPagesResult(state: const PagedViewState(), pages: [pages[i]]),
          );
        case Err(:final failure):
          if (before.started) _failedRefresh.add(view);
          next[view] = before.copyWith(
            loading: false,
            refreshing: false,
            failure: failure,
          );
      }
    }
    state = next;
    reloaded();
  }

  /// Loads the next pages of [view], unless it cannot load now. [visible] is
  /// how many of the view's cards its column shows when it asks — what tells a
  /// filtered column whether loading still turns up matches.
  Future<void> loadMore(V view, {int? visible}) async {
    final current = state[view];
    if (current == null) return;
    final plan = const PlanViewLoad()(
      ViewLoadRequest(
        state: current,
        filtered: ref.read(filterStateProvider).narrowsTickets,
        visible: visible,
      ),
    );
    if (plan == null) return;
    final generation = _generation;
    final cancel = _cancel;
    _set(view, plan.loading);
    final pages = await Future.wait([
      for (final page in plan.pages) _fetch(view, page: page, cancel: cancel),
    ]);
    // A rebuild cancels [cancel] at once but bumps [_generation] only once it
    // runs — after this continuation, which reading [state] would then run
    // early, folding the stale pages into the new board's views.
    if (!ref.mounted || cancel.isCancelled || generation != _generation) {
      return;
    }
    _set(
      view,
      const ApplyViewPages()(
        ViewPagesResult(state: state[view] ?? plan.loading, pages: pages),
      ),
    );
  }

  /// Tries [view]'s failed page again: a failed refresh loads the view over.
  Future<void> retry(V view) {
    if (_failedRefresh.contains(view)) return _reload([view]);
    final current = state[view];
    if (current != null) _set(view, current.copyWith(failure: null));
    return loadMore(view);
  }

  /// [fetchPage], with whatever it throws (a keychain or database error the
  /// data layer let through) as a failed page, so the view never stays loading.
  Future<Result<ViewPage>> _fetch(
    V view, {
    required int page,
    required CancelSignal cancel,
  }) async {
    try {
      return await fetchPage(
        view,
        page: page,
        limit: kPagedViewPageSize,
        cancel: cancel,
      );
    } catch (e) {
      return Err(UnexpectedFailure('Loading page $page failed: $e', cause: e));
    }
  }

  void _set(V view, PagedViewState value) => state = {...state, view: value};
}
