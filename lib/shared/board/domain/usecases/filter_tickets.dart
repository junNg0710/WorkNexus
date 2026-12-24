import 'package:collection/collection.dart';

import '../../../../core/domain/entities/account.dart';
import '../../../../core/domain/entities/provider_entity.dart';
import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/domain/value_objects/ticket_sort.dart';
import '../../../../core/domain/value_objects/unified_status.dart';
import '../../../../core/domain/value_objects/zentao_board_status.dart';
import '../../../../core/domain/value_objects/zentao_module_of.dart';
import '../../../../core/usecase/usecase.dart';
import '../../../../core/util/fold_text.dart';
import '../entities/filter_state.dart';
import '../value_objects/saved_view.dart';
import 'compare_tickets.dart';
import 'is_assigned_to_me.dart';
import 'is_related_to_me.dart';

/// Everything needed to filter/group tickets, kept as plain data so the logic is
/// pure and unit-testable with no Flutter/IO.
class BoardQuery {
  const BoardQuery({
    required this.tickets,
    required this.filter,
    required this.accountWorkspace,
    required this.now,
    this.workspaceOrder = const [],
    this.accounts = const {},
    this.sort = boardDefaultSort,
  });

  final List<Ticket> tickets;
  final FilterState filter;

  /// accountId → workspaceId, for workspace scoping.
  final Map<String, String> accountWorkspace;

  /// Reference time for the "Today" saved view.
  final DateTime now;

  /// Workspace ids in display order (for the List view sort).
  final List<String> workspaceOrder;

  /// The order of the cards within each board column.
  final TicketSort sort;

  /// Value equality, so a provider rebuilt with the same inputs (a loading
  /// flag flipping upstream, a settings change that left the scope alone) does
  /// not re-filter, re-group and re-sort the board for every consumer. The
  /// ticket lists mostly hold the same instances between emissions, so the
  /// element comparison short-circuits on identity.
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BoardQuery &&
          filter == other.filter &&
          now == other.now &&
          sort == other.sort &&
          const ListEquality<Ticket>().equals(tickets, other.tickets) &&
          const MapEquality<String, String>().equals(
            accountWorkspace,
            other.accountWorkspace,
          ) &&
          const ListEquality<String>().equals(
            workspaceOrder,
            other.workspaceOrder,
          ) &&
          const MapEquality<String, Account>().equals(accounts, other.accounts);

  @override
  int get hashCode => Object.hash(
    filter,
    now,
    sort,
    const ListEquality<Ticket>().hash(tickets),
    const MapEquality<String, String>().hash(accountWorkspace),
    const ListEquality<String>().hash(workspaceOrder),
    const MapEquality<String, Account>().hash(accounts),
  );

  /// accountId → Account, for user assignment matching.
  final Map<String, Account> accounts;

  /// The same board under another [filter] — e.g. without one of its chips,
  /// to count what picking another value would show.
  BoardQuery withFilter(FilterState filter) => BoardQuery(
    tickets: tickets,
    filter: filter,
    accountWorkspace: accountWorkspace,
    now: now,
    workspaceOrder: workspaceOrder,
    accounts: accounts,
    sort: sort,
  );
}

/// Whether a ticket satisfies a built-in saved view.
bool savedViewMatches(
  SavedView view,
  Ticket t,
  DateTime now, [
  Account? account,
]) {
  switch (view) {
    case SavedView.all:
      return true;
    case SavedView.today:
      final u = t.updatedAt;
      return u != null && now.difference(u).inHours.abs() < 24;
    case SavedView.mine:
      if (account == null) {
        return t.status == UnifiedStatus.todo ||
            t.status == UnifiedStatus.inprogress;
      }
      if (t.status == UnifiedStatus.done ||
          t.providerStatus.trim().toLowerCase() == 'closed') {
        return false;
      }
      return const IsAssignedToMe()(t, account);
    case SavedView.related:
      if (account == null) {
        return t.status == UnifiedStatus.todo ||
            t.status == UnifiedStatus.inprogress;
      }
      if (t.status == UnifiedStatus.done ||
          t.providerStatus.trim().toLowerCase() == 'closed') {
        return false;
      }
      return const IsRelatedToMe()(t, account);
    case SavedView.review:
      return t.status == UnifiedStatus.review;
    case SavedView.blocked:
      return t.status == UnifiedStatus.blocked;
  }
}

/// Applies the full [FilterState] (workspace + saved view + chip filters +
/// search) to the ticket list. Order is preserved from the input.
class FilterTickets extends UseCase<List<Ticket>, BoardQuery> {
  const FilterTickets();

  static const _fold = FoldText();

  Account? _resolveAccount(BoardQuery q, Ticket t) {
    final direct = q.accounts[t.accountId];
    if (direct != null) return direct;
    for (final a in q.accounts.values) {
      if (a.providerType == t.providerType) return a;
    }
    return null;
  }

  @override
  List<Ticket> call(BoardQuery q) {
    final f = q.filter;
    // A title or an ID, "#" or not: what the search field asks for.
    final query = _fold(f.search.trim()).replaceFirst('#', '');
    return q.tickets.where((t) {
      // Workspace scope.
      if (f.workspaceId != 'all') {
        if (q.accountWorkspace[t.accountId] != f.workspaceId) return false;
      }
      final account = _resolveAccount(q, t);
      if (!savedViewMatches(f.savedView, t, q.now, account)) {
        return false;
      }
      if (f.providers.isNotEmpty && !f.providers.contains(t.providerType)) {
        return false;
      }
      if (f.accountIds.isNotEmpty && !f.accountIds.contains(t.accountId)) {
        return false;
      }
      if (f.projectIds.isNotEmpty && !f.projectIds.contains(t.projectId)) {
        return false;
      }
      if (f.statuses.isNotEmpty && !f.statuses.contains(t.status)) return false;
      if (f.priorities.isNotEmpty && !f.priorities.contains(t.priority)) {
        return false;
      }
      if (f.severities.isNotEmpty &&
          !(t.severity != null && f.severities.contains(t.severity))) {
        return false;
      }
      // The people filters ask one question — is one of these people on the
      // ticket, in the role they were picked for — so a ticket passes when
      // any of them matches (its assignee, or who resolved it, or who opened
      // it), not only when all do.
      if (f.assignees.isNotEmpty ||
          f.resolvers.isNotEmpty ||
          f.reporters.isNotEmpty) {
        final entity = t.providerEntity;
        final bug = entity is ZenTaoBugEntity ? entity : null;
        final matches =
            _anySelected(f.assignees, _assigneeValues(t)) ||
            (bug != null && f.resolvers.contains(bug.resolvedBy ?? '')) ||
            (bug != null && f.reporters.contains(bug.openedBy ?? ''));
        if (!matches) return false;
      }
      if (f.reviewers.isNotEmpty &&
          !_anySelected(f.reviewers, _reviewerValues(t))) {
        return false;
      }
      if (f.bugTypes.isNotEmpty || f.resolutions.isNotEmpty) {
        final entity = t.providerEntity;
        final bugType = entity is ZenTaoBugEntity
            ? (entity.bugType ?? '').toLowerCase()
            : '';
        final resolution = entity is ZenTaoBugEntity
            ? (entity.resolution ?? '').toLowerCase()
            : '';
        if (f.bugTypes.isNotEmpty && !f.bugTypes.contains(bugType)) {
          return false;
        }
        if (f.resolutions.isNotEmpty && !f.resolutions.contains(resolution)) {
          return false;
        }
      }
      if (f.zentaoStatuses.isNotEmpty &&
          !f.zentaoStatuses.contains(zentaoStatusOf(t))) {
        return false;
      }
      if (f.confirmations.isNotEmpty) {
        final entity = t.providerEntity;
        if (entity is! ZenTaoBugEntity ||
            !f.confirmations.contains('${entity.confirmed ?? 0}')) {
          return false;
        }
      }
      if (f.modules.isNotEmpty &&
          !f.modules.contains(zentaoModuleOf(t) ?? '')) {
        return false;
      }
      if (query.isNotEmpty &&
          !_fold(t.title).contains(query) &&
          !t.externalKey.toLowerCase().contains(query)) {
        return false;
      }
      return true;
    }).toList();
  }

  bool _anySelected(Set<String> selected, List<String> values) =>
      values.any(selected.contains);

  List<String> _assigneeValues(Ticket ticket) {
    final entity = ticket.providerEntity;
    if (entity is GitLabItemEntity && entity.assignees.isNotEmpty) {
      return entity.assignees;
    }
    // A ZenTao bug counts as "mine" if I'm the current assignee OR I resolved it
    // OR I opened it: ZenTao reassigns a bug to the reporter on resolve, so a bug
    // I resolved is no longer assigned to me and would otherwise vanish from the
    // "my tickets" filter (Resolved/Verify column). The current assignee is kept
    // first (possibly '') so the "unassigned" sentinel filter still works.
    if (entity is ZenTaoBugEntity) {
      return <String>{
        ticket.assignee ?? '',
        if ((entity.resolvedByHandle ?? '').isNotEmpty)
          entity.resolvedByHandle!,
        if ((entity.openedByHandle ?? '').isNotEmpty) entity.openedByHandle!,
      }.toList();
    }
    return [ticket.assignee ?? ''];
  }

  List<String> _reviewerValues(Ticket ticket) {
    final entity = ticket.providerEntity;
    if (entity is GitLabItemEntity && entity.reviewers.isNotEmpty) {
      return entity.reviewers;
    }
    return const [''];
  }
}
