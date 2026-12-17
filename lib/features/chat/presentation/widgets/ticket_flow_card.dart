import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/util/ticket_flow_labels.dart';
import '../../../../core/widgets/hover_surface.dart';
import '../../../../core/widgets/ticket_kind_icon.dart';
import '../../../../l10n/app_localizations.dart';
import '../providers/chat_providers.dart';
import 'chat_view_in_chat_link.dart';
import 'linked_ticket_view.dart';
import 'preview_ink.dart';
import 'ticket_card_footer.dart';
import 'ticket_flow_labels.dart';
import 'ticket_step_bar.dart';

/// A bug, task or merge request mentioned in a chat, in the panel beside it:
/// what it is and the stage it is at, who has it and what to do next.
/// [onViewInChat] leads to the message. Under that message it is a
/// `TicketPreviewCard`.
///
/// The ticket is the live one: a change made here, beside the chat or on the
/// board shows in all of them.
class TicketFlowCard extends ConsumerWidget {
  const TicketFlowCard({
    super.key,
    required this.url,
    required this.thread,
    this.onViewInChat,
  });

  final String url;

  /// The chat it is shown in, which can be told about a change.
  final ChatThreadKey thread;
  final VoidCallback? onViewInChat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (:ticket, :flow, :stage, :note, loading: _) = watchLinkedTicket(
      ref,
      AppL10n.of(context),
      url,
    );
    final c = context.colors;
    final s = context.spacing;
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: context.sizes.ticketCard),
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.all(s.xl),
        decoration: BoxDecoration(
          color: PreviewInk.of(context).fill,
          border: Border.all(color: c.border),
          borderRadius: BorderRadius.circular(context.radii.lg),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          spacing: s.md,
          children: [
            _Heading(
              kind: ticketKind(url),
              reference: ticketReference(url),
              status: stage,
              statusColor: flow == null
                  ? c.textTertiary
                  : ticketToneColor(c, flow.tone),
              title: ticket?.title ?? note,
              known: ticket != null,
              onTap: () => openLinkedTicket(ref, url, ticket),
            ),
            if (flow != null && stage != null)
              TicketStepBar(flow: flow, stage: stage, labelled: false),
            if (ticket != null)
              TicketCardFooter(
                ticket: ticket,
                reference: ticketReference(url),
                thread: thread,
                compact: true,
                onViewInChat: onViewInChat,
              )
            else if (onViewInChat case final view?)
              ChatViewInChatLink(onTap: view),
          ],
        ),
      ),
    );
  }
}

/// Icon of its kind, reference and stage, then the title; opens the ticket.
class _Heading extends StatelessWidget {
  const _Heading({
    required this.kind,
    required this.reference,
    required this.status,
    required this.statusColor,
    required this.title,
    required this.known,
    required this.onTap,
  });

  final String? kind;
  final String reference;
  final String? status;
  final Color statusColor;
  final String title;

  /// Whether [title] is the ticket's, not a note about it missing.
  final bool known;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = context.spacing;
    final ink = PreviewInk.of(context);
    final small = context.typography.bodySm.copyWith(color: ink.meta);
    final strong = small.copyWith(fontWeight: FontWeight.w600);
    return HoverSurface(
      onTap: onTap,
      borderRadius: BorderRadius.circular(context.radii.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        spacing: s.xxs,
        children: [
          Row(
            spacing: s.sm,
            children: [
              TicketKindIcon(kind, size: context.sizes.iconSm),
              Expanded(child: Text(reference, style: strong)),
              if (status case final status?)
                Text(status, style: strong.copyWith(color: statusColor)),
            ],
          ),
          Text(
            title,
            maxLines: known ? 3 : 2,
            overflow: TextOverflow.ellipsis,
            style: known
                ? context.typography.body.copyWith(
                    color: ink.text,
                    fontWeight: FontWeight.w500,
                  )
                : small,
          ),
        ],
      ),
    );
  }
}
