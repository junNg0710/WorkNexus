import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/hover_surface.dart';
import '../../../../core/widgets/ticket_kind_icon.dart';
import '../../../../l10n/app_localizations.dart';
import '../providers/chat_providers.dart';
import 'linked_ticket_view.dart';
import 'preview_ink.dart';
import 'ticket_action_runner.dart';
import 'ticket_flow_labels.dart';
import 'ticket_main_action.dart';
import 'ticket_person_label.dart';
import 'ticket_step_bar.dart';

/// One of the tickets a message links, in a list of them (`TicketFlowList`):
/// what it is, where it is on its way and the action that moves it on. The
/// rest is on the ticket, which a tap opens.
class TicketFlowRow extends ConsumerWidget {
  const TicketFlowRow({
    super.key,
    required this.url,
    required this.thread,
    this.showPerson = true,
  });

  final String url;
  final ChatThreadKey thread;

  /// Who has it is left out where there is no room.
  final bool showPerson;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppL10n.of(context);
    final s = context.spacing;
    final t = context.typography;
    final ink = PreviewInk.of(context);
    final (:ticket, :flow, :stage, :note, loading: _) = watchLinkedTicket(
      ref,
      l,
      url,
    );
    final small = t.bodySm.copyWith(color: ink.meta);
    final strong = small.copyWith(fontWeight: FontWeight.w600);
    final reference = ticketReference(url);
    final main = ticket == null
        ? null
        : watchTicketActions(ref, l, ticket).main;
    final who = ticket == null || !showPerson
        ? null
        : switch (watchTicketPerson(ref, ticket, thread.accountId)) {
            (person: null, user: _, name: _) => l.chatTicketUnassigned,
            (person: (name: _, isMe: true, opened: _), user: _, name: _) =>
              l.chatYou,
            (person: _, user: _, :final name) => name,
          };
    return HoverSurface(
      onTap: () => openLinkedTicket(ref, url, ticket),
      padding: EdgeInsets.symmetric(horizontal: s.xl, vertical: s.md),
      child: Row(
        spacing: s.lg,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  spacing: s.sm,
                  children: [
                    TicketKindIcon(ticketKind(url), size: context.sizes.iconSm),
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(text: reference, style: strong),
                            // After an en space, the gap the icon has too.
                            if (flow != null)
                              TextSpan(
                                text: '\u2002$stage',
                                style: strong.copyWith(
                                  color: ink.words(context, flow.tone),
                                ),
                              ),
                            if (who != null) TextSpan(text: '\u2002$who'),
                          ],
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: small,
                      ),
                    ),
                  ],
                ),
                Text(
                  ticket?.title ?? note,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ticket == null
                      ? small
                      : t.cardTitle.copyWith(
                          color: ink.text,
                          fontWeight: FontWeight.w600,
                        ),
                ),
                if (flow != null && stage != null)
                  Container(
                    constraints: BoxConstraints(
                      maxWidth: context.sizes.ticketProgress,
                    ),
                    padding: EdgeInsets.only(top: s.xs, bottom: s.xxs),
                    // Its stage is named above.
                    child: ExcludeSemantics(
                      child: TicketStepBar(
                        flow: flow,
                        stage: stage,
                        labelled: false,
                        thin: true,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (main != null && ticket != null)
            ConstrainedBox(
              constraints: BoxConstraints(
                minWidth: context.sizes.ticketRowAction,
              ),
              child: TicketMainAction(
                label: main.label,
                compact: true,
                onTap: () => runTicketActionFromChat(
                  context,
                  ref,
                  action: main,
                  ticket: ticket,
                  reference: reference,
                  thread: thread,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
