import 'package:flutter/material.dart';

import '../../../../core/domain/entities/activity_event.dart';
import '../../../../core/domain/entities/comment.dart';
import '../../../../core/domain/entities/provider_entity.dart';
import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/inline_image.dart';
import '../../../../core/widgets/rich_body_text.dart';
import '../../../../l10n/app_localizations.dart';
import '../util/activity_action_parts.dart';
import '../util/image_fallback.dart';
import 'attachment_chip.dart';
import 'attachment_kinds.dart';
import 'attachment_video_frame.dart';
import 'comment_files.dart';
import 'timeline_headline.dart';
import 'timeline_item.dart';

/// A comment in the merged comments/activity timeline: "author commented"
/// over the body and its attached files in a card.
class CommentTile extends StatelessWidget {
  const CommentTile(
    this.comment, {
    super.key,
    this.html = false,
    this.isFirst = false,
    this.isLast = false,
    this.imageLoader,
    this.imageFallback,
    this.ticket,
    this.onOpenFile,
  });
  final Comment comment;

  /// Whether the comment is HTML (see `isHtmlBody`).
  final bool html;
  final bool isFirst;
  final bool isLast;
  final ImageBytesLoader? imageLoader;
  final ImageFallback? imageFallback;

  /// The ticket the comment is on, for a still of an attached video.
  final Ticket? ticket;
  final ValueChanged<TicketAttachment>? onOpenFile;

  @override
  Widget build(BuildContext context) {
    final files = comment.attachments;
    return TimelineItem(
      marker: TimelineAvatar(comment.authorName),
      isFirst: isFirst,
      isLast: isLast,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TimelineHeadline(
            actor: comment.authorName,
            action: AppL10n.of(context).commentedAction,
            at: comment.createdAt,
          ),
          SizedBox(height: context.spacing.sm),
          _NoteCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (files.isEmpty || comment.body.trim().isNotEmpty)
                  RichBodyText(
                    comment.body,
                    html: html,
                    height: 1.55,
                    imageLoader: imageLoader,
                    imageFallbackUrl: imageFallback?.resolveUrl,
                    onOpenImage: imageFallback?.open,
                  ),
                if (files.isNotEmpty)
                  CommentFiles(
                    files,
                    ticket: ticket,
                    imageLoader: imageLoader,
                    imageFallback: imageFallback,
                    onOpenFile: onOpenFile,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A non-comment event in the timeline (created, assigned, resolved, …), with
/// the note and files a state change carried.
class ActivityRow extends StatelessWidget {
  const ActivityRow(
    this.event, {
    super.key,
    this.isFirst = false,
    this.isLast = false,
    this.files = const [],
    this.onOpenFile,
    this.ticket,
  });
  final ActivityEvent event;
  final bool isFirst;
  final bool isLast;

  /// The ticket's attachments. The event only names its files, so a chip
  /// opens the attachment whose title matches; one with no match (the file
  /// was since deleted) stays a plain label.
  final List<TicketAttachment> files;
  final ValueChanged<TicketAttachment>? onOpenFile;

  /// The ticket [files] belong to; set, a video draws as a frame with a
  /// still (as chat shows one) instead of a chip.
  final Ticket? ticket;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = context.spacing;
    final note = event.detail ?? '';
    return TimelineItem(
      marker: TimelineEventIcon(activityKindOf(event.action)),
      isFirst: isFirst,
      isLast: isLast,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TimelineHeadline(
            actor: event.actor,
            action: event.action,
            at: event.at,
            compact: true,
          ),
          if (note.isNotEmpty) ...[
            SizedBox(height: s.sm),
            _NoteCard(
              child: Text(
                note,
                style: context.typography.body.copyWith(
                  color: c.textPrimary,
                  height: 1.55,
                ),
              ),
            ),
          ],
          if (event.attachments.isNotEmpty) ...[
            SizedBox(height: s.sm),
            Wrap(
              spacing: s.xs,
              runSpacing: s.xs,
              children: [
                for (final name in event.attachments)
                  switch ((onOpenFile, _fileNamed(name), ticket)) {
                    (final open?, final file?, final t?)
                        when kVideoExts.contains(attachmentExt(file)) =>
                      AttachmentVideoFrame(
                        ticket: t,
                        attachment: file,
                        onTap: () => open(file),
                      ),
                    (final open?, final file?, _) => AttachmentChip(
                      name,
                      onTap: () => open(file),
                    ),
                    _ => AttachmentChip(name),
                  },
              ],
            ),
          ],
        ],
      ),
    );
  }

  TicketAttachment? _fileNamed(String name) {
    final key = name.trim().toLowerCase();
    for (final f in files) {
      if (f.title.trim().toLowerCase() == key) return f;
    }
    return null;
  }
}

/// The bordered card holding a comment body or a state change's note.
class _NoteCard extends StatelessWidget {
  const _NoteCard({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: context.spacing.lg,
        vertical: context.spacing.md,
      ),
      decoration: BoxDecoration(
        color: c.surfaceSubtle,
        borderRadius: BorderRadius.circular(context.radii.md),
        border: Border.all(color: c.border),
      ),
      child: child,
    );
  }
}
