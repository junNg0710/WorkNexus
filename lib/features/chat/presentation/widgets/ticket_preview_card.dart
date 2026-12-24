import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/domain/value_objects/linked_item_kind.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/hover_surface.dart';
import '../../../../core/widgets/ticket_kind_icon.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/usecases/describe_merge_request_change.dart';
import '../../domain/usecases/describe_ticket_facts.dart';
import '../../domain/usecases/parse_merge_request_link.dart';
import '../providers/chat_providers.dart';
import 'linked_ticket_view.dart';
import 'merge_request_rows.dart';
import 'preview_frame.dart';
import 'preview_ink.dart';
import 'ticket_card_footer.dart';
import 'ticket_fact_rows.dart';
import 'ticket_flow_labels.dart';
import 'ticket_step_bar.dart';

/// The one bug, task or merge request a message links, under it: what it is
/// over its title, which open it, then where it is on its way, who has it and
/// what to do next.
///
/// The ticket is the live one: a change made here, beside the chat or on the
/// board shows in all of them.
class TicketPreviewCard extends ConsumerWidget {
  const TicketPreviewCard({super.key, required this.url, required this.thread});

  final String url;

  /// The chat it is shown in, which can be told about a change.
  final ChatThreadKey thread;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (:ticket, :flow, :stage, :note, :loading) = watchLinkedTicket(
      ref,
      AppL10n.of(context),
      url,
    );
    final s = context.spacing;
    final t = context.typography;
    final ink = PreviewInk.of(context);
    final kind = ticketKind(url);
    final change = ticket == null
        ? null
        : const DescribeMergeRequestChange()(ticket);
    final mergeRequest =
        const ParseMergeRequestLink()(url)?.kind == LinkedItemKind.mergeRequest;
    final facts = ticket == null ? null : const DescribeTicketFacts()(ticket);
    // What the rows under the title need while the ticket loads.
    final rows = switch (kind) {
      _ when mergeRequest => MergeRequestRows.heightOf(context) + s.lg,
      'bug' || 'task' => TicketFactRows.heightOf(context) + s.lg,
      _ => 0.0,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        HoverSurface(
          onTap: () => openLinkedTicket(ref, url, ticket),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              PreviewHeader(
                icon: ticketKindGlyph(kind),
                tint: ticketKindColor(context.colors, kind),
                name: ticketReference(url),
                meta: ticketMeta(context, ticket, url),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(s.xl, s.md, s.xl, s.lg),
                child: Text(
                  ticket?.title ?? note,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: ticket == null
                      ? t.bodySm.copyWith(color: ink.meta)
                      : t.cardTitle.copyWith(
                          color: ink.text,
                          fontWeight: FontWeight.w600,
                        ),
                ),
              ),
            ],
          ),
        ),
        if (ticket != null)
          Padding(
            padding: EdgeInsets.fromLTRB(s.xl, 0, s.xl, s.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              spacing: s.lg,
              children: [
                if (change != null) MergeRequestRows(change: change),
                if (facts != null) TicketFactRows(ticket: ticket, facts: facts),
                if (flow != null && stage != null)
                  TicketStepBar(flow: flow, stage: stage),
                TicketCardFooter(
                  ticket: ticket,
                  // A task's hours are in the row above.
                  withHours: facts == null,
                  reference: ticketReference(url),
                  thread: thread,
                ),
              ],
            ),
          )
        else if (loading)
          // The steps and the person are about to come, and the rows above
          // them.
          SizedBox(height: context.sizes.ticketPreviewRest + rows),
      ],
    );
  }
}
