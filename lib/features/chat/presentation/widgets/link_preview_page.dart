import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../domain/entities/link_preview.dart';
import '../../domain/usecases/name_linked_page.dart';
import 'link_preview_lines.dart';
import 'preview_ink.dart';

/// A web page a message links. With a picture, the picture leads at the
/// card's width, then the site, title and description under it; without
/// one, a globe tile stands beside them. While the page is read, the compact
/// form's outline holds its place.
class LinkPreviewPage extends StatelessWidget {
  const LinkPreviewPage({
    super.key,
    required this.url,
    required this.preview,
    required this.loading,
  });

  final String url;
  final LinkPreview? preview;
  final bool loading;

  /// The shape of a page's share picture (1200 × 630 as a rule).
  static const pictureAspect = 1.91;

  @override
  Widget build(BuildContext context) {
    final s = context.spacing;
    final padding = EdgeInsets.fromLTRB(s.xl, s.md, s.xl, s.lg);
    if (loading) {
      return Padding(
        padding: padding,
        child: _Compact(
          text: SizedBox(
            height: context.sizes.linkPreviewTile,
            child: const LinkPreviewSkeleton(widths: [0.3, 0.8]),
          ),
        ),
      );
    }
    final page = preview;
    final (:host, :title) = const NameLinkedPage()(url, title: page?.title);
    final site = page?.siteName?.trim();
    final image = page?.imageUrl;
    final text = LinkPreviewText(
      host: host,
      site: site == null || site.isEmpty ? host : site,
      title: title,
      description: page?.description,
      mark: image == null ? LinkPreviewMark.none : LinkPreviewMark.letter,
    );
    if (image == null) {
      return Padding(
        padding: padding,
        child: _Compact(text: text),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        AspectRatio(
          aspectRatio: pictureAspect,
          child: ColoredBox(
            color: PreviewInk.of(context).line,
            child: CachedNetworkImage(
              imageUrl: image,
              fit: BoxFit.cover,
              // Drawn as wide as the card at most, so decoded no wider.
              memCacheWidth:
                  (context.sizes.ticketCard *
                          MediaQuery.devicePixelRatioOf(context))
                      .ceil(),
              errorWidget: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
        ),
        Padding(padding: padding, child: text),
      ],
    );
  }
}

/// A page without a picture: a globe tile, then what the page says.
class _Compact extends StatelessWidget {
  const _Compact({required this.text});

  final Widget text;

  @override
  Widget build(BuildContext context) {
    final ink = PreviewInk.of(context);
    final side = context.sizes.linkPreviewTile;
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: side),
      child: Row(
        spacing: context.spacing.xl,
        children: [
          ExcludeSemantics(
            child: Container(
              width: side,
              height: side,
              decoration: BoxDecoration(
                color: ink.meta.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(context.radii.md),
              ),
              child: Icon(
                LucideIcons.globe300,
                size: context.sizes.iconLg,
                color: ink.meta,
              ),
            ),
          ),
          Expanded(child: text),
        ],
      ),
    );
  }
}
