import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/util/labels.dart';
import '../../../../core/widgets/hover_surface.dart';
import '../../../../core/widgets/merge_request_state_pill.dart';
import '../../../../core/widgets/ticket_kind_icon.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/usecases/parse_merge_request_link.dart';
import 'chat_style.dart';
import 'linked_ticket_view.dart';
import 'preview_frame.dart';
import 'preview_ink.dart';
import 'ticket_flow_labels.dart';
import 'ticket_person_label.dart';

/// A ZenTao story or a GitLab / GitHub issue a message links, under it: its
/// title and state, live. A tap opens it beside the chat, or its page while
/// it could not be loaded.
class ItemPreviewCard extends ConsumerWidget {
  const ItemPreviewCard({
    super.key,
    required this.url,
    required this.accountId,
  });

  final String url;

  /// The account of the chat, which knows people by more than their login.
  final String accountId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.spacing;
    final t = context.typography;
    final ink = PreviewInk.of(context);
    final (:ticket, flow: _, stage: _, :note, :loading) = watchLinkedTicket(
      ref,
      AppL10n.of(context),
      url,
    );
    final quiet = t.secondary.copyWith(
      color: ink.meta,
      height: kChatLineHeight,
    );
    return HoverSurface(
      onTap: () => openLinkedTicket(ref, url, ticket),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          PreviewHeader(
            icon: ticketKindGlyph(ticketKind(url)),
            name: ticketReference(url),
            meta: ticketMeta(context, ticket, url),
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: s.xl, vertical: s.lg),
            child: ticket == null
                // As tall while it loads as with both lines.
                ? Text(loading ? '$note\n' : note, style: quiet)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        ticket.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: t.bodyStrong.copyWith(
                          color: ink.text,
                          fontWeight: FontWeight.w600,
                          height: kChatLineHeight,
                        ),
                      ),
                      Text(
                        _state(context, ref, ticket),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: quiet,
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  /// "Open, assigned to Lisa".
  String _state(BuildContext context, WidgetRef ref, Ticket ticket) {
    final l = AppL10n.of(context);
    final state = const ParseMergeRequestLink()(url) == null
        ? statusLabel(l, ticket.status)
        : mergeRequestState(
            context,
            ticket.providerStatus,
            ticket.providerType,
          ).$2;
    final (:person, user: _, :name) = watchTicketPerson(ref, ticket, accountId);
    if (person == null) return state;
    final how = switch (person) {
      (name: _, isMe: _, opened: true) => 'opened',
      (name: _, isMe: true, opened: _) => 'me',
      _ => 'other',
    };
    return l.chatItemState(state, how, name);
  }
}
