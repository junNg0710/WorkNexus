import 'package:flutter/material.dart';

import '../../../../core/domain/entities/provider_entity.dart';
import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/inline_image.dart';
import '../util/image_fallback.dart';
import 'attachment_chip.dart';
import 'attachment_kinds.dart';
import 'attachment_video_frame.dart';

/// The files attached beside a comment's text: an image is drawn in place, as
/// one inside the text is, a video as a frame, anything else as a chip that
/// opens it.
class CommentFiles extends StatelessWidget {
  const CommentFiles(
    this.files, {
    super.key,
    this.ticket,
    this.imageLoader,
    this.imageFallback,
    this.onOpenFile,
  });

  final List<TicketAttachment> files;

  /// The ticket [files] belong to; a video needs it for its still.
  final Ticket? ticket;
  final ImageBytesLoader? imageLoader;
  final ImageFallback? imageFallback;
  final ValueChanged<TicketAttachment>? onOpenFile;

  @override
  Widget build(BuildContext context) {
    final loader = imageLoader;
    final open = onOpenFile;
    final t = ticket;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final file in files)
          if (loader != null && kInlineImageExts.contains(attachmentExt(file)))
            InlineImage(
              key: ValueKey(file.url),
              url: file.url,
              loader: loader,
              fallbackUrl: imageFallback?.resolveUrl,
              onOpenImage: imageFallback?.open,
            )
          else
            Padding(
              padding: EdgeInsets.symmetric(vertical: context.spacing.xs),
              child:
                  t != null &&
                      open != null &&
                      kVideoExts.contains(attachmentExt(file))
                  ? AttachmentVideoFrame(
                      ticket: t,
                      attachment: file,
                      onTap: () => open(file),
                    )
                  : AttachmentChip(
                      file.title,
                      onTap: open == null ? null : () => open(file),
                    ),
            ),
      ],
    );
  }
}
