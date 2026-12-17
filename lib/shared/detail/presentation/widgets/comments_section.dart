import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/locator.dart';
import '../../../../core/domain/adapters/ticket_detail_service.dart';
import '../../../../core/domain/entities/activity_event.dart';
import '../../../../core/domain/entities/comment.dart';
import '../../../../core/domain/entities/provider_entity.dart';
import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/util/body_format.dart';
import '../../../../l10n/app_localizations.dart';
import '../detail_providers.dart';
import '../util/image_fallback.dart';
import 'attachment_viewer_dialog.dart';
import 'comment_composer.dart';
import 'comment_tile.dart';

/// The ticket's comments and activity as one timeline, oldest first, with a
/// composer under it that posts to the provider. Sits at the foot of the
/// "Original" tab, below the description.
class CommentsSection extends ConsumerWidget {
  const CommentsSection({
    super.key,
    required this.ticket,
    required this.imageFallback,
    this.commentsOnly = false,
    this.composer = true,
    this.empty,
  });

  /// What an empty thread says; "No activity yet" when null.
  final String? empty;

  final Ticket ticket;

  /// The comments alone, without the other activity.
  final bool commentsOnly;

  /// Whether the box to write a comment follows the thread; off where the
  /// page keeps one of its own.
  final bool composer;

  /// Comments share the ticket's provider context, so inline images get the
  /// same "open in browser" fallback as the description.
  final ImageFallback imageFallback;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final comments = [
      for (final cm
          in ref.watch(commentsProvider(ticket.id)).asData?.value ??
              const <Comment>[])
        // Local-only notes are gone as a feature; old ones stay hidden.
        if (cm.origin == CommentOrigin.provider) cm,
    ];
    // Activity that isn't a comment (comments are drawn as cards).
    final activity = commentsOnly
        ? const <ActivityEvent>[]
        : (ref.watch(activityProvider(ticket.id)).asData?.value ??
                  const <ActivityEvent>[])
              .where((a) => a.action != 'commented');
    // Activity rows name their files; these are what a name resolves to.
    final files = switch (ticket.providerEntity) {
      ZenTaoBugEntity(:final attachments) => attachments,
      _ => const <TicketAttachment>[],
    };
    final items = <(DateTime, Object)>[
      for (final cm in comments) (cm.createdAt, cm),
      for (final a in activity) (a.at, a),
    ]..sort((x, y) => x.$1.compareTo(y.$1));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (items.isEmpty)
          Text(
            empty ?? AppL10n.of(context).noActivityYet,
            style: context.typography.secondary.copyWith(color: c.textTertiary),
          ),
        // Comments and notes are often copied (a link, a build URL), so the
        // thread is one selectable area — a drag can span entries; links and
        // chips still tap. The composer stays out of it.
        SelectionArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, (_, item)) in items.indexed)
                switch (item) {
                  final Comment cm => CommentTile(
                    cm,
                    html: isHtmlBody(ticket.providerType, cm.body),
                    isFirst: i == 0,
                    isLast: i == items.length - 1,
                    imageLoader: (url) => getIt<TicketDetailService>()
                        .fetchTicketImage(ticket, url),
                    imageFallback: imageFallback,
                    ticket: ticket,
                    onOpenFile: (f) => showAttachmentViewer(context, ticket, f),
                  ),
                  final ActivityEvent a => ActivityRow(
                    a,
                    isFirst: i == 0,
                    isLast: i == items.length - 1,
                    files: files,
                    onOpenFile: (f) => showAttachmentViewer(context, ticket, f),
                    ticket: ticket,
                  ),
                  _ => const SizedBox.shrink(),
                },
            ],
          ),
        ),
        if (composer) ...[
          SizedBox(height: context.spacing.md),
          // Never a draft carried over to the next ticket the panel shows.
          CommentComposer(key: ValueKey(ticket.id), ticket: ticket),
        ],
      ],
    );
  }
}
