import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

import '../../../../core/domain/entities/provider_entity.dart';
import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/domain/usecases/describe_ticket_flow.dart';
import '../../../../core/domain/usecases/find_ticket_due.dart';
import '../../../../core/domain/value_objects/linked_item_kind.dart';
import '../../../../core/domain/value_objects/provider_type.dart';
import '../../../../core/util/ticket_due_label.dart' show TicketDueTone;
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

/// The quiet line beside the reference: the product a bug is in, the
/// execution a task is in, how urgent a story is, where an issue or a merge
/// request is. Of one not loaded, only what its link says.
String ticketMeta(BuildContext context, Ticket? ticket, String url) {
  final l = AppL10n.of(context);
  // How bad a bug is, when a task is due and how many files a merge request
  // touches are said under the title.
  final project = const ParseMergeRequestLink()(url)?.project ?? '';
  if (ticket == null) return project;
  return switch (ticket.providerEntity) {
    ZenTaoBugEntity(:final productName) => productName ?? '',
    ZenTaoTaskEntity(:final executionName) => executionName ?? '',
    GitLabItemEntity() || GitHubItemEntity() => project,
    _ when ticketKind(url) == 'story' => l.chatTicketPriority(
      ticket.priority.level + 1,
    ),
    _ => '',
  };
}

/// "Due today", "Due Thursday", "2 days late" — late only while there is
/// still work to do on it; due today or before (and not late) is [soon].
/// Null without a due date.
({String text, TicketDueTone tone})? ticketDue(
  BuildContext context,
  Ticket ticket,
) {
  final l = AppL10n.of(context);
  final now = DateTime.now();
  final due = const FindTicketDue()(ticket, now: now);
  if (due == null) return null;
  final open = const DescribeTicketFlow()(ticket)?.open ?? false;
  final locale = Localizations.localeOf(context).toString();
  final text = switch (due.days) {
    final d when d < 0 && open => l.chatTicketLate(-d),
    0 => l.chatTicketDueToday,
    1 => l.chatTicketDueTomorrow,
    > 1 && < 7 => l.chatTicketDue(DateFormat.EEEE(locale).format(due.day)),
    _ when due.day.year == now.year => l.chatTicketDue(
      DateFormat.MMMd(locale).format(due.day),
    ),
    _ => l.chatTicketDue(DateFormat.yMMMd(locale).format(due.day)),
  };
  final tone = switch (due.days) {
    < 0 when open => TicketDueTone.late,
    <= 0 => TicketDueTone.soon,
    _ => TicketDueTone.plain,
  };
  return (text: text, tone: tone);
}
