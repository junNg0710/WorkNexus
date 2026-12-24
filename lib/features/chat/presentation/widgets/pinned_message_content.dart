import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/domain/usecases/describe_ticket_flow.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/chat_colors.dart';
import '../../../../core/util/ticket_flow_labels.dart';
import '../../../../core/widgets/ticket_kind_icon.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/entities/chat_message.dart';
import '../../domain/usecases/list_message_links.dart';
import '../../domain/value_objects/message_content.dart';
import '../providers/chat_providers.dart';
import '../providers/chat_work_providers.dart';
import 'chat_labels.dart';
import 'chat_link_thumb.dart';
import 'chat_privacy_mask.dart';
import 'ci_job_labels.dart';
import 'reply_media_thumb.dart';
import 'ticket_flow_labels.dart';

/// What a pinned message says (up to three lines) and, apart from it, the one
/// thing it carries: a picture, a video, a file, a linked ticket or a page.
class PinnedMessageContent extends ConsumerWidget {
  const PinnedMessageContent({
    super.key,
    required this.thread,
    required this.message,
  });

  final ChatThreadKey thread;
  final ChatMessage message;

  static const _lines = 3;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final content = message.content;
    final media = !message.deleted && ReplyMediaThumb.shows(content);
    final links = const ListMessageLinks()(message);
    final url =
        links.tickets.firstOrNull ??
        links.jobs.firstOrNull ??
        links.pages.firstOrNull;
    final job = links.tickets.isNotEmpty || links.jobs.isEmpty
        ? null
        : watchCiJob(ref, links.jobs.first);
    final ticket = links.tickets.isEmpty
        ? null
        : ref.watch(chatLinkedTicketProvider(links.tickets.first)).ticket;
    final page =
        links.tickets.isNotEmpty || links.jobs.isNotEmpty || links.pages.isEmpty
        ? null
        : ref.watch(chatLinkPreviewProvider(links.pages.first)).value;
    final pageTitle = page?.title;
    final preview = message.deleted
        ? AppL10n.of(context).chatRetracted
        : chatPreview(context, message);
    // A link that ends the text and shows as what it leads to is not spelled
    // out as well.
    final text =
        url != null &&
            (ticket != null || job != null || pageTitle != null) &&
            preview.endsWith(url)
        ? preview.substring(0, preview.length - url.length).trim()
        : preview;
    return ChatPrivacyFade(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: context.spacing.md,
        children: [
          if (media)
            _Attached(
              leading: ReplyMediaThumb(
                accountId: thread.accountId,
                content: content,
              ),
              title: switch (content) {
                ImageContent(:final name) => name,
                FileContent(:final name) => name,
                _ => text,
              },
              detail: switch (content) {
                ImageContent(:final size) => formatFileSize(size),
                FileContent(:final size) => formatFileSize(size),
                _ => '',
              },
            )
          else if (text.isNotEmpty)
            Text(
              text,
              maxLines: _lines,
              overflow: TextOverflow.ellipsis,
              style: context.typography.prose.copyWith(
                color: context.colors.textPrimary,
                height: 1.5,
              ),
            ),
          if (url != null && ticket != null)
            _Ticket(url: url, ticket: ticket)
          else if (job != null)
            _Attached(
              leading: Icon(LucideIcons.package300, color: context.colors.ci),
              title: ciJobTitle(AppL10n.of(context), job),
              detail: job.action,
            )
          else if (url != null && pageTitle != null)
            _Attached(
              leading: page?.imageUrl == null
                  ? Icon(
                      LucideIcons.link300,
                      color: context.colors.textSecondary,
                    )
                  : ChatLinkThumb(url: url, imageUrl: page?.imageUrl),
              title: pageTitle,
              detail: page?.siteName ?? chatLinkSite(url),
            ),
        ],
      ),
    );
  }
}

class _Ticket extends StatelessWidget {
  const _Ticket({required this.url, required this.ticket});

  final String url;
  final Ticket ticket;

  @override
  Widget build(BuildContext context) {
    final flow = const DescribeTicketFlow()(ticket);
    return _Attached(
      leading: TicketKindIcon(ticketKind(url)),
      title: ticket.title,
      detail: [
        ticketReference(url),
        if (flow != null) ticketStageLabel(AppL10n.of(context), flow, ticket),
      ].join(', '),
    );
  }
}

/// A thumbnail or icon, a name and a quiet detail, set into the card.
class _Attached extends StatelessWidget {
  const _Attached({
    required this.leading,
    required this.title,
    required this.detail,
  });

  final Widget leading;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = context.spacing;
    return Container(
      padding: EdgeInsets.all(s.md),
      decoration: BoxDecoration(
        color: context.chatColors.inset,
        borderRadius: BorderRadius.circular(context.radii.card),
      ),
      child: Row(
        spacing: s.lg,
        children: [
          leading,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.typography.bodyStrong.copyWith(
                    color: c.textPrimary,
                  ),
                ),
                if (detail.isNotEmpty)
                  Text(
                    detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.typography.bodySm.copyWith(
                      color: c.textSecondary,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
