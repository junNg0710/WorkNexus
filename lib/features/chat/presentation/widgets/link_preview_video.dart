import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../domain/entities/link_preview.dart';
import '../../domain/value_objects/web_links.dart';
import 'chat_play_disc.dart';
import 'link_preview_lines.dart';
import 'preview_ink.dart';

/// A YouTube video by its picture, with play over it, then YouTube's mark,
/// its title and channel. As tall before its preview is there as after.
class LinkPreviewVideo extends StatelessWidget {
  const LinkPreviewVideo({
    super.key,
    required this.url,
    required this.preview,
    required this.loading,
  });

  final String url;
  final LinkPreview? preview;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final s = context.spacing;
    final image = preview?.imageUrl;
    final title = preview?.title?.trim() ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        AspectRatio(
          aspectRatio: 16 / 9,
          child: Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(color: PreviewInk.of(context).line),
              if (image != null)
                CachedNetworkImage(
                  imageUrl: image,
                  // The picture is 4:3 with bars above and below the video.
                  fit: BoxFit.cover,
                  memCacheWidth:
                      (context.sizes.ticketCard *
                              MediaQuery.devicePixelRatioOf(context))
                          .ceil(),
                  errorWidget: (_, _, _) => const SizedBox.shrink(),
                ),
              Center(child: ChatPlayDisc(size: context.sizes.linkPreviewPlay)),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(s.xl, s.md, s.xl, s.lg),
          child: loading
              ? SizedBox(
                  // The room the site, a title line and a channel line take.
                  height: LinkPreviewText.heightOf(context),
                  child: const LinkPreviewSkeleton(widths: [0.3, 0.8, 0.5]),
                )
              : LinkPreviewText(
                  host: kYouTubeHost,
                  site: kYouTubeName,
                  title: title.isEmpty ? kYouTubeName : title,
                  description: preview?.description,
                  mark: LinkPreviewMark.youtube,
                ),
        ),
      ],
    );
  }
}
