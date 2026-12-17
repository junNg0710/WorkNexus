import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

import '../../../../core/domain/entities/provider_entity.dart';
import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/domain/value_objects/linked_item_kind.dart';
import '../../../../core/domain/value_objects/provider_type.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/usecases/describe_ticket_flow.dart';
import '../../domain/usecases/find_linked_ticket.dart';
import '../../domain/usecases/find_ticket_due.dart';
import '../../domain/usecases/parse_merge_request_link.dart';
import '../../domain/value_objects/ticket_flow.dart';

/// Wording, colours and icons of linked tickets.

String ticketStepLabel(AppL10n l, TicketStep step) => switch (step) {
  TicketStep.notConfirmed => l.chatStepNotConfirmed,
  TicketStep.confirmed => l.chatStepConfirmed,
  TicketStep.resolved => l.chatStepResolved,
  TicketStep.closed => l.chatStepClosed,
  TicketStep.notStarted => l.chatStepNotStarted,
  TicketStep.doing => l.chatStepDoing,
  TicketStep.paused => l.chatStepPaused,
  TicketStep.done => l.chatStepDone,
  TicketStep.canceled => l.chatStepCanceled,
  TicketStep.inReview => l.chatStepInReview,
  TicketStep.approved => l.chatStepApproved,
  TicketStep.merged => l.chatStepMerged,
};

Color ticketToneColor(AppColors c, TicketTone tone) => switch (tone) {
  TicketTone.fresh => c.error,
  TicketTone.active => c.warning,
  TicketTone.paused => c.textSecondary,
  TicketTone.settled => c.success,
  TicketTone.quiet => c.textTertiary,
};

/// How a ZenTao bug was resolved, in the app's language; a server's own
/// resolution as it is. Null when it was not.
String? ticketResolutionLabel(AppL10n l, String? resolution) =>
    switch (resolution?.trim().toLowerCase()) {
      null || '' => null,
      'fixed' => l.taskDetailResolutionFixed,
      'bydesign' => l.taskDetailResolutionByDesign,
      'duplicate' => l.taskDetailResolutionDuplicate,
      'external' => l.taskDetailResolutionExternal,
      'notrepro' => l.taskDetailResolutionNotRepro,
      'willnotfix' => l.taskDetailResolutionWontFix,
      'postponed' => l.taskDetailResolutionPostponed,
      'tostory' => l.taskDetailResolutionToStory,
      _ => resolution?.trim(),
    };

/// The name of the stage [ticket] is at: the step's, or for a bug put down
/// without a fix how it was ("Won't fix").
String ticketStageLabel(AppL10n l, TicketFlow flow, Ticket ticket) {
  final step = flow.steps[flow.current];
  final resolution = switch (ticket.providerEntity) {
    ZenTaoBugEntity(:final resolution)
        when step == TicketStep.resolved && flow.tone == TicketTone.paused =>
      ticketResolutionLabel(l, resolution),
    _ => null,
  };
  return resolution ?? ticketStepLabel(l, step);
}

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
