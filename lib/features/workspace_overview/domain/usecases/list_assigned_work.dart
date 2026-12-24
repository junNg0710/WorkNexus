import '../../../../core/domain/entities/account.dart';
import '../../../../core/domain/entities/provider_entity.dart';
import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/domain/value_objects/priority.dart';
import '../../../../core/domain/value_objects/provider_type.dart';
import '../../../../core/domain/value_objects/unified_status.dart';
import '../../../../core/util/priority_labels.dart';
import '../../../../shared/board/domain/usecases/is_assigned_to_me.dart';
import '../entities/assigned_work_item.dart';

class ListAssignedWorkInput {
  const ListAssignedWorkInput({required this.tickets, required this.accounts});

  final Iterable<Ticket> tickets;
  final Iterable<Account> accounts;
}

/// Pure use case: (tickets, accounts of the active workspace) → sorted open items.
/// Assigned  = the ticket is the owning account's own ([IsAssignedToMe])
/// Reviewer  = the account's user is asked to review (PR/MR only) and has not
///             approved yet
/// Open      = status not in {done, closed} (and raw status not in finished statuses)
/// Sort      = due asc (so overdue first, undated last) → in progress →
///             priority → updatedAt desc
class ListAssignedWork {
  const ListAssignedWork();

  static const _finishedStatuses = {
    'done',
    'closed',
    'cancel',
    'resolved',
    'merged',
  };

  static bool isOpen(Ticket t) {
    if (t.status == UnifiedStatus.done) return false;
    final raw = t.providerStatus.trim().toLowerCase();
    if (_finishedStatuses.contains(raw)) return false;
    if (t.providerEntity case final GitHubItemEntity gh) {
      if (gh.merged == true) return false;
    }
    return true;
  }

  static String formatDisplayKey(Ticket t) {
    final key = t.externalKey;
    final type = t.externalType?.trim().toLowerCase();
    return switch (t.providerType) {
      ProviderType.zentao => switch (type) {
        'bug' => 'BUG-$key',
        'task' => 'TASK-$key',
        'story' => 'STORY-$key',
        _ => key,
      },
      ProviderType.gitlab => switch (type) {
        'mergerequest' => '!$key',
        _ => '#$key',
      },
      ProviderType.github => '#$key',
      ProviderType.jira => key,
    };
  }

  static DateTime? extractDue(Ticket t) {
    if (t.providerEntity
        case ZenTaoBugEntity(:final deadline?) ||
            ZenTaoTaskEntity(:final deadline?)) {
      if (_parseDue(deadline) case final due?) return due;
    }
    for (final l in t.labels) {
      final raw = l.startsWith('deadline:')
          ? l.substring(9)
          : l.startsWith('due:')
          ? l.substring(4)
          : null;
      if (raw != null) {
        if (_parseDue(raw) case final due?) return due;
      }
    }
    return null;
  }

  /// [raw] as a due moment, or null for none. ZenTao writes "no deadline" as
  /// `0000-00-00`, which [DateTime.tryParse] reads as a date in year -1 — so
  /// always overdue. A bare date is due by the end of that day, not at its
  /// first second.
  static DateTime? _parseDue(String raw) {
    final parsed = DateTime.tryParse(raw.trim());
    if (parsed == null || parsed.year < 1) return null;
    if (raw.contains(':')) return parsed;
    return DateTime(
      parsed.year,
      parsed.month,
      parsed.day + 1,
    ).subtract(const Duration(seconds: 1));
  }

  /// Whether [t] waits for a review by [account]'s user. Matched on logins,
  /// as the account knows its user; items stored before they were kept only
  /// have the reviewers' display names.
  static bool _awaitsReviewBy(Ticket t, Account account) {
    final reviewers = switch (t.providerEntity) {
      // Approved already: nothing left for them to do.
      GitLabItemEntity(userHasApproved: true) => const <String>[],
      GitLabItemEntity(:final reviewerLogins, :final reviewers) ||
      GitHubItemEntity(
        :final reviewerLogins,
        :final reviewers,
      ) => reviewerLogins.isNotEmpty ? reviewerLogins : reviewers,
      _ => const <String>[],
    };
    return reviewers.any((r) => IsAssignedToMe.isHandleOf(r, account));
  }

  List<AssignedWorkItem> call(ListAssignedWorkInput input) {
    final accountMap = {for (final a in input.accounts) a.id: a};
    final items = <AssignedWorkItem>[];

    for (final ticket in input.tickets) {
      final account = accountMap[ticket.accountId];
      if (account == null || !isOpen(ticket)) continue;

      final AssignedReason reason;
      if (const IsAssignedToMe()(ticket, account)) {
        reason = AssignedReason.assignee;
      } else if (_awaitsReviewBy(ticket, account)) {
        reason = AssignedReason.reviewer;
      } else {
        continue;
      }

      final (author, additions, deletions) = switch (ticket.providerEntity) {
        GitLabItemEntity(:final author, :final additions, :final deletions) ||
        GitHubItemEntity(
          :final author,
          :final additions,
          :final deletions,
        ) => (author, additions, deletions),
        _ => (null, null, null),
      };
      items.add(
        AssignedWorkItem(
          ticketId: ticket.id,
          provider: ticket.providerType,
          externalType: ticket.externalType,
          displayKey: formatDisplayKey(ticket),
          title: ticket.title,
          status: ticket.status,
          statusLabel: ticket.providerStatus,
          reason: reason,
          priority: hasExplicitPriority(ticket) ? ticket.priority : null,
          author: author,
          additions: additions,
          deletions: deletions,
          due: extractDue(ticket),
          updatedAt: ticket.updatedAt,
        ),
      );
    }

    return items..sort(_compare);
  }

  static int _compare(AssignedWorkItem a, AssignedWorkItem b) {
    final (aDue, bDue) = (a.due, b.due);
    if (aDue != null && bDue != null) {
      final byDue = aDue.compareTo(bDue);
      if (byDue != 0) return byDue;
    } else if (aDue != null || bDue != null) {
      return aDue != null ? -1 : 1;
    }
    final byProgress = _progress(a) - _progress(b);
    if (byProgress != 0) return byProgress;
    final byPriority = _level(a) - _level(b);
    if (byPriority != 0) return byPriority;
    // Newest first; an item without a date goes last.
    final epoch = DateTime(0);
    final byUpdated = (b.updatedAt ?? epoch).compareTo(a.updatedAt ?? epoch);
    return byUpdated != 0 ? byUpdated : a.ticketId.compareTo(b.ticketId);
  }

  static int _progress(AssignedWorkItem i) =>
      i.status == UnifiedStatus.inprogress ? 0 : 1;

  static int _level(AssignedWorkItem i) =>
      (i.priority ?? Priority.medium).level;
}
