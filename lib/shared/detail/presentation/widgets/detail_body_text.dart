import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/locator.dart';
import '../../../../core/di/providers.dart';
import '../../../../core/domain/adapters/ticket_detail_service.dart';
import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/util/body_format.dart';
import '../../../../core/widgets/markdown_text.dart';
import '../../../../core/widgets/rich_body_text.dart';
import '../util/image_fallback.dart';

/// A ticket's body as its provider wrote it, selectable, with its pictures
/// loaded through the provider (opened in the browser where they can't be);
/// [empty] in a quiet line when there is none.
///
/// [markdown] shows text written elsewhere (a translation) the same way.
class DetailBodyText extends ConsumerWidget {
  const DetailBodyText({
    super.key,
    required this.ticket,
    this.markdown,
    this.empty,
  });

  final Ticket ticket;
  final String? markdown;
  final String? empty;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = markdown ?? ticket.body;
    final empty = this.empty;
    if (empty != null && text.trim().isEmpty) {
      return Text(
        empty,
        style: context.typography.body.copyWith(
          color: context.colors.textSecondary,
        ),
      );
    }
    final fallback = ImageFallback.forTicket(
      ticket,
      ref.watch(lookupsProvider).accounts[ticket.accountId],
    );
    final prose = context.typography.prose;
    final service = getIt<TicketDetailService>();
    return SelectionArea(
      child: markdown != null
          ? MarkdownText(
              text,
              imageLoader: (url) => service.fetchTicketImage(ticket, url),
              imageFallbackUrl: fallback.resolveUrl,
              onOpenImage: fallback.open,
            )
          : RichBodyText(
              text,
              html: isHtmlBody(ticket.providerType, text),
              fontSize: prose.fontSize ?? 14,
              height: prose.height ?? 1.6,
              imageLoader: (url) => service.fetchTicketImage(ticket, url),
              imageFallbackUrl: fallback.resolveUrl,
              onOpenImage: fallback.open,
            ),
    );
  }
}
