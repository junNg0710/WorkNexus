import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/usecase/usecase.dart';
import 'scope_paged_view_tickets.dart';

/// The cached tickets a paged board leaves out because a view that loaded
/// does not list them where their stored status says it should: the views
/// passed them over (see [ScopePagedViewTickets]). Their stored rows are out of
/// date — the ticket changed on the server (closed, moved, …) after it was
/// last read — so they are the ones to read again.
///
/// Only for views that list by status alone: a view of another kind (the
/// user's own bugs) leaves out tickets that are not stale at all.
class FindLeftViewTickets<V>
    extends UseCase<List<Ticket>, PagedViewScopeQuery<V>> {
  const FindLeftViewTickets();

  @override
  List<Ticket> call(PagedViewScopeQuery<V> q) {
    final shown = ScopePagedViewTickets.shownBy(q);
    return [
      for (final t in q.tickets)
        if (!shown(t)) t,
    ];
  }
}
