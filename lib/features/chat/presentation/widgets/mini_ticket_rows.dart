import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/contrast.dart';
import '../../../../core/theme/semantic.dart';
import '../../../../core/util/labels.dart';
import '../../../../core/util/ticket_due_label.dart' show TicketDueTone;
import '../../../../core/widgets/merge_request_state_pill.dart';
import '../../../../core/widgets/ticket_kind_icon.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/usecases/describe_merge_request_change.dart';
import '../../domain/usecases/describe_ticket_facts.dart';
import '../../domain/usecases/parse_merge_request_link.dart';
import '../../domain/value_objects/ticket_person.dart';
import '../providers/chat_providers.dart';
import 'linked_ticket_view.dart';
import 'merge_request_change_parts.dart';
import 'mini_preview_row.dart';
import 'preview_ink.dart';
import 'ticket_fact_parts.dart';
import 'ticket_flow_labels.dart';
import 'ticket_person_label.dart';

/// A bug, task or merge request a message links, in a short preview: what
/// it is, its title and stage; then a merge request's branches, size,
/// approvals and what holds it back, or a bug's or task's levels, module,
/// person, due date and a task's hours. A tap opens it as its card does.
class MiniTicketRow extends ConsumerWidget {
  const MiniTicketRow({super.key, required this.url, required this.thread});

  final String url;
  final ChatThreadKey thread;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppL10n.of(context);
    final ink = PreviewInk.of(context);
    final (:ticket, :flow, :stage, :note, loading: _) = watchLinkedTicket(
      ref,
      l,
      url,
    );
    final kind = ticketKind(url);
    final title = ticket?.title ?? note;
    return MiniPreviewRow(
      lead: Icon(
        ticketKindGlyph(kind),
        size: context.sizes.miniPreviewIcon,
        color: ticketKindColor(context.colors, kind),
      ),
      reference: ticketReference(url),
      title: title,
      tooltip: title,
      status: flow == null ? null : stage,
      statusColor: flow == null ? null : ink.words(context, flow.tone),
      facts: ticket == null ? const [] : _facts(context, ref, ticket),
      keepFacts: true,
      onTap: () => openLinkedTicket(ref, url, ticket),
    );
  }

  List<MiniFact> _facts(BuildContext context, WidgetRef ref, Ticket ticket) {
    final l = AppL10n.of(context);
    final c = context.colors;
    final ink = PreviewInk.of(context);
    Color on(Color color) => readableOn(color, ink.fill, towards: ink.text);
    const strong = FontWeight.w600;
    if (const DescribeMergeRequestChange()(ticket) case final change?) {
      return [
        if ((change.source, change.target) case (final from?, final to?))
          miniFact('$from \u2192 $to', shrinks: true),
        if (change.files case final files?) miniFact(l.chatMrFiles(files)),
        if (change.additions case final added?)
          miniFact('+$added', color: on(c.success), weight: strong),
        if (change.deletions case final removed?)
          miniFact('\u2212$removed', color: on(c.error), weight: strong),
        if (change.approvals case final approvals?)
          miniFact(
            mergeRequestApprovalsText(l, approvals),
            color: approvals.done ? on(c.success) : null,
          ),
        if (change.flag case final flag?)
          miniFact(
            switch (flag) {
              MergeRequestFlag.conflicts => l.chatMrConflicts,
              MergeRequestFlag.draft => l.chatMrDraft,
            },
            color: flag == MergeRequestFlag.conflicts ? on(c.error) : null,
            weight: strong,
          ),
      ];
    }
    final facts = const DescribeTicketFacts()(ticket);
    if (facts == null) return const [];
    final module = watchTicketModulePath(ref, ticket)?.split('/').last.trim();
    final due = ticketDue(context, ticket);
    final hours = facts.hours;
    return [
      if (facts.severity case final level?)
        miniFact(
          severityCode(level),
          color: on(severityColor(c, level) ?? ink.meta),
          weight: strong,
        ),
      miniFact(
        priorityCode(facts.priority),
        color: on(priorityColor(c, facts.priority)),
        weight: strong,
      ),
      if (module != null && module.isNotEmpty) miniFact(module, shrinks: true),
      miniFact(_person(l, ref, ticket), shrinks: true),
      if (due != null)
        miniFact(
          due.text,
          color: switch (due.tone) {
            TicketDueTone.plain => null,
            TicketDueTone.soon => on(c.warning),
            TicketDueTone.late => on(c.error),
          },
        ),
      if (hours != null)
        miniFact(
          l.chatTicketHours(
            ticketHoursText(hours.logged),
            ticketHoursText(hours.left),
          ),
        ),
    ];
  }

  String _person(AppL10n l, WidgetRef ref, Ticket ticket) {
    final (:person, user: _, :name) = watchTicketPerson(
      ref,
      ticket,
      thread.accountId,
    );
    return _personText(l, person, name) ?? l.chatTicketUnassigned;
  }
}

/// Who has a ticket, by the [name] the chat knows them by (not the tool's
/// login), as its card says it; null when no one does.
String? _personText(AppL10n l, TicketPerson? person, String name) =>
    switch (person) {
      null => null,
      (name: _, isMe: _, opened: true) => l.chatTicketOpenedBy(name),
      (name: _, isMe: true, opened: _) => l.chatTicketAssignedYou,
      _ => l.chatTicketAssigned(name),
    };

/// A story or an issue a message links, in a short preview: what it is, its
/// title and state, then who has it.
class MiniItemRow extends ConsumerWidget {
  const MiniItemRow({super.key, required this.url, required this.accountId});

  final String url;

  /// The account of the chat, which knows people by more than their login.
  final String accountId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppL10n.of(context);
    final ink = PreviewInk.of(context);
    final (:ticket, flow: _, stage: _, :note, loading: _) = watchLinkedTicket(
      ref,
      l,
      url,
    );
    final title = ticket?.title ?? note;
    final who = ticket == null
        ? null
        : watchTicketPerson(ref, ticket, accountId);
    final person = who == null ? null : _personText(l, who.person, who.name);
    return MiniPreviewRow(
      lead: Icon(
        ticketKindGlyph(ticketKind(url)),
        size: context.sizes.miniPreviewIcon,
        color: ink.meta,
      ),
      reference: ticketReference(url),
      title: title,
      tooltip: title,
      status: ticket == null
          ? null
          : const ParseMergeRequestLink()(url) == null
          ? statusLabel(l, ticket.status)
          : mergeRequestState(
              context,
              ticket.providerStatus,
              ticket.providerType,
            ).$2,
      facts: [if (person != null) miniFact(person, shrinks: true)],
      onTap: () => openLinkedTicket(ref, url, ticket),
    );
  }
}
