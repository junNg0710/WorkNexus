import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/providers.dart';
import '../../../../core/domain/entities/comment.dart';
import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/widgets/app_segmented_tabs.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/detail/presentation/detail_providers.dart';
import '../../../../shared/detail/presentation/util/image_fallback.dart';
import '../../../../shared/detail/presentation/widgets/comments_section.dart';
import '../../../../shared/detail/presentation/widgets/detail_section_card.dart';

/// What happened to a ticket and what was said on it, oldest first, or only
/// what was said. The box to write a comment sits at the page's foot.
class ZenTaoActivityCard extends ConsumerStatefulWidget {
  const ZenTaoActivityCard({super.key, required this.ticket});

  final Ticket ticket;

  @override
  ConsumerState<ZenTaoActivityCard> createState() => _ZenTaoActivityCardState();
}

class _ZenTaoActivityCardState extends ConsumerState<ZenTaoActivityCard> {
  bool _commentsOnly = false;

  @override
  Widget build(BuildContext context) {
    final l = AppL10n.of(context);
    final ticket = widget.ticket;
    final comments = (ref.watch(commentsProvider(ticket.id)).value ?? const [])
        .where((c) => c.origin == CommentOrigin.provider)
        .length;
    return DetailSectionCard(
      title: l.activity,
      trailing: [
        AppSegmentedTabs(
          tabs: [
            AppSegmentedTab(
              label: l.viewAll,
              active: !_commentsOnly,
              onTap: () => setState(() => _commentsOnly = false),
            ),
            AppSegmentedTab(
              label: l.comments,
              count: comments > 0 ? comments : null,
              active: _commentsOnly,
              onTap: () => setState(() => _commentsOnly = true),
            ),
          ],
        ),
      ],
      blocks: [
        Padding(
          padding: DetailSectionCard.inset(context),
          child: CommentsSection(
            ticket: ticket,
            imageFallback: ImageFallback.forTicket(
              ticket,
              ref.watch(lookupsProvider).accounts[ticket.accountId],
            ),
            commentsOnly: _commentsOnly,
            composer: false,
            empty: _commentsOnly ? l.ticketNoComments : null,
          ),
        ),
      ],
    );
  }
}
