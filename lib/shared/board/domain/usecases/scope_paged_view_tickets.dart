import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/usecase/usecase.dart';
import '../value_objects/paged_view_loads.dart';
import 'compare_tickets.dart';

/// A paged board's cached tickets and what its views have loaded.
class PagedViewScopeQuery<V> {
  const PagedViewScopeQuery({
    required this.tickets,
    required this.loads,
    required this.viewOf,
    this.order = compareByIdDesc,
  });

  /// The board's tickets in the local database (already scoped to its
  /// account, type and product/execution).
  final List<Ticket> tickets;
  final PagedViewLoads<V> loads;

  /// The view a ticket's column draws on.
  final V Function(Ticket ticket) viewOf;

  /// The order the server pages every view in: newest first.
  final int Function(Ticket a, Ticket b) order;
}

/// The tickets a paged board shows, local-first: a ticket a view has loaded
/// this session, or — for a view that has not loaded yet (still loading,
/// failed, offline, or not asked for) — whatever the database holds for it.
///
/// Once a view loads, it prunes the cached tickets the server no longer lists
/// there, in place: all of them once every page is in; while pages are left,
/// only those its loaded pages pass over (a cached ticket that sorts before
/// the last one loaded would have come with them). One that sorts after may
/// be on a page still to come, so it stays — a switch to another product
/// keeps its cards while the first page loads, rather than dropping all but
/// that page's.
class ScopePagedViewTickets<V>
    extends UseCase<List<Ticket>, PagedViewScopeQuery<V>> {
  const ScopePagedViewTickets();

  @override
  List<Ticket> call(PagedViewScopeQuery<V> q) {
    final shown = shownBy(q);
    return [
      for (final t in q.tickets)
        if (shown(t)) t,
    ];
  }

  /// Whether the board shows a cached ticket of [q], by the rule above.
  static bool Function(Ticket) shownBy<V>(PagedViewScopeQuery<V> q) {
    final loaded = {for (final ids in q.loads.ids.values) ...?ids};
    final unloaded = {
      for (final MapEntry(:key, :value) in q.loads.ids.entries)
        if (value == null) key,
    };
    // The last ticket, in the server's order, each partial view has loaded.
    final last = <V, Ticket>{};
    for (final t in q.tickets) {
      final view = q.viewOf(t);
      if (!loaded.contains(t.id) || !q.loads.partial.contains(view)) continue;
      final before = last[view];
      if (before == null || q.order(t, before) > 0) last[view] = t;
    }
    bool keepsCached(Ticket t) {
      final view = q.viewOf(t);
      if (unloaded.contains(view)) return true;
      if (!q.loads.partial.contains(view)) return false;
      final end = last[view];
      return end == null || q.order(t, end) > 0;
    }

    return (t) => loaded.contains(t.id) || keepsCached(t);
  }
}
