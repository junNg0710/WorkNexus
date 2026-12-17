import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

import '../../../../core/domain/entities/provider_entity.dart';
import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/domain/usecases/describe_ticket_flow.dart';
import '../../../../core/domain/usecases/find_ticket_due.dart';
import '../../../../core/domain/value_objects/linked_item_kind.dart';
import '../../../../core/domain/value_objects/provider_type.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/usecases/find_linked_ticket.dart';
import '../../domain/usecases/parse_merge_request_link.dart';

/// Wording and icons of linked tickets.

/// `Bug #123`, `MR !12` — what a link names, known before it is loaded.
String ticketReference(String url) {
  if (FindLinkedTicket.parse(url) case final t?) {
    return '${t.type[0].toUpperCase()}${t.type.substring(1)} #${t.id}';
  }
  final link = const ParseMergeRequestLink()(url);
  return switch (link) {
    null => url,
    (
      kind: LinkedItemKind.issue,
      :final number,
      provider: _,
      host: _,
      project: _,
    ) =>
      'Issue #$number',
    (
      provider: ProviderType.gitlab,
      :final number,
      kind: _,
      host: _,
      project: _,
    ) =>
      'MR !$number',
    (:final number, provider: _, kind: _, host: _, project: _) => 'PR #$number',
  };
}

/// The kind of the ticket [url] leads to, as `TicketKindIcon` takes it; null
/// for a merge request.
String? ticketKind(String url) =>
    FindLinkedTicket.parse(url)?.type ??
    (const ParseMergeRequestLink()(url)?.kind == LinkedItemKind.issue
        ? 'issue'
        : null);

/// The quiet line beside the reference: how bad a bug is, when a task is due,
/// how urgent a story is, where an issue or a merge request is and how many
/// files that one touches. Of one not loaded, only what its link says.
String ticketMeta(BuildContext context, Ticket? ticket, String url) {
  final l = AppL10n.of(context);
  String changes(int? files) => [
    ?const ParseMergeRequestLink()(url)?.project,
    if (files != null) l.chatMrFiles(files),
  ].join(', ');
  if (ticket == null) return changes(null);
  return switch (ticket.providerEntity) {
    ZenTaoBugEntity(:final severity) => switch (severity ?? ticket.severity) {
      final level? when level > 0 => l.chatTicketSeverity(level),
      _ => '',
    },
    ZenTaoTaskEntity(:final isParent, :final subtasks)
        when isParent || subtasks.isNotEmpty =>
      l.chatTicketParent(subtasks.length),
    ZenTaoTaskEntity() => _due(context, ticket),
    GitLabItemEntity(:final changedFiles) => changes(changedFiles),
    GitHubItemEntity(:final changedFiles) => changes(changedFiles),
    _ when ticketKind(url) == 'story' => l.chatTicketPriority(
      ticket.priority.level + 1,
    ),
    _ => '',
  };
}

/// "Due today", "Due Thursday", "2 days late" — late only while there is
/// still work to do on it.
String _due(BuildContext context, Ticket ticket) {
  final l = AppL10n.of(context);
  final now = DateTime.now();
  final due = const FindTicketDue()(ticket, now: now);
  if (due == null) return l.chatTicketNoDue;
  final open = const DescribeTicketFlow()(ticket)?.open ?? false;
  final locale = Localizations.localeOf(context).toString();
  return switch (due.days) {
    final d when d < 0 && open => l.chatTicketLate(-d),
    0 => l.chatTicketDueToday,
    1 => l.chatTicketDueTomorrow,
    > 1 && < 7 => l.chatTicketDue(DateFormat.EEEE(locale).format(due.day)),
    _ when due.day.year == now.year => l.chatTicketDue(
      DateFormat.MMMd(locale).format(due.day),
    ),
    _ => l.chatTicketDue(DateFormat.yMMMd(locale).format(due.day)),
  };
}
