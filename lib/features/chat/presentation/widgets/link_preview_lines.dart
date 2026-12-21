import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/chat_preview_colors.dart';
import '../../../../core/theme/contrast.dart';
import 'chat_avatar.dart';
import 'chat_style.dart';
import 'preview_ink.dart';

/// What sits before a page's address on its card.
enum LinkPreviewMark {
  /// Nothing: the globe tile beside the text says it is a page.
  none,

  /// The site's letter on a tile of its own colour.
  letter,

  /// YouTube's play mark on its red.
  youtube,
}

/// A linked page's site, then its [title] (two lines at most) and what it
/// says of itself ([description], likewise).
class LinkPreviewText extends StatelessWidget {
  const LinkPreviewText({
    super.key,
    required this.host,
    required this.site,
    required this.title,
    this.description,
    this.mark = LinkPreviewMark.none,
  });

  /// The address without `www.`.
  final String host;

  /// The site's own name, whose first letter is on its tile.
  final String site;
  final String title;
  final String? description;
  final LinkPreviewMark mark;

  /// How tall one line of each is: the site's, the title's and the
  /// description's.
  static double heightOf(BuildContext context) {
    final t = context.typography;
    final scale = MediaQuery.textScalerOf(context);
    return [t.bodySm, t.bodyStrong, t.secondary].fold(
          0.0,
          (sum, style) =>
              sum + scale.scale(style.fontSize ?? 12) * kChatLineHeight,
        ) +
        2 * context.spacing.xxs;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.typography;
    final ink = PreviewInk.of(context);
    final description = this.description?.trim() ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      spacing: context.spacing.xxs,
      children: [
        Row(
          spacing: context.spacing.sm,
          children: [
            switch (mark) {
              LinkPreviewMark.none => const SizedBox.shrink(),
              LinkPreviewMark.letter => LinkSiteTile(site: site),
              LinkPreviewMark.youtube => const _YouTubeTile(),
            },
            Flexible(
              child: Text(
                host,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.bodySm.copyWith(
                  color: ink.meta,
                  height: kChatLineHeight,
                ),
              ),
            ),
          ],
        ),
        Text(
          title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: t.bodyStrong.copyWith(
            color: ink.text,
            fontWeight: FontWeight.w600,
            height: kChatLineHeight,
          ),
        ),
        if (description.isNotEmpty)
          Text(
            description,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: t.secondary.copyWith(
              color: ink.meta,
              height: kChatLineHeight,
            ),
          ),
      ],
    );
  }
}

/// The site's first letter on a small tile, its colour picked by the name so
/// a site keeps it from card to card.
class LinkSiteTile extends StatelessWidget {
  const LinkSiteTile({super.key, required this.site, this.size});

  final String site;

  /// The tile's side; the one before a site's address by default.
  final double? size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fill = chatNameHue(c, site.toLowerCase());
    final letter = site.trim().isEmpty
        ? '?'
        : String.fromCharCode(site.trim().runes.first).toUpperCase();
    return _Tile(
      fill: fill,
      size: size,
      child: Text(
        letter,
        style: context.typography.caption.copyWith(
          color: _inkOn(c, fill),
          fontWeight: FontWeight.w700,
          height: 1,
        ),
      ),
    );
  }
}

class _YouTubeTile extends StatelessWidget {
  const _YouTubeTile();

  @override
  Widget build(BuildContext context) => _Tile(
    fill: kYouTubeRed,
    child: Icon(
      LucideIcons.play300,
      size: context.sizes.iconXs,
      color: _inkOn(context.colors, kYouTubeRed),
    ),
  );
}

class _Tile extends StatelessWidget {
  const _Tile({required this.fill, required this.child, this.size});

  final Color fill;
  final Widget child;
  final double? size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: size ?? context.sizes.linkPreviewSite,
      height: size ?? context.sizes.linkPreviewSite,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(context.radii.xs),
      ),
      child: child,
    ),
  );
}

/// White or near-black, whichever reads better on [fill].
Color _inkOn(AppColors c, Color fill) =>
    contrastRatio(c.onScrim, fill) >= contrastRatio(c.onColorInk, fill)
    ? c.onScrim
    : c.onColorInk;

/// Where those lines will be while the page is read: a bar for each of
/// [widths], a share of the room there is.
class LinkPreviewSkeleton extends StatelessWidget {
  const LinkPreviewSkeleton({super.key, required this.widths});

  final List<double> widths;

  @override
  Widget build(BuildContext context) {
    final s = context.spacing;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: s.sm,
      children: [
        for (final width in widths)
          FractionallySizedBox(
            widthFactor: width,
            child: Container(
              height: s.lg,
              decoration: BoxDecoration(
                color: PreviewInk.of(context).line,
                borderRadius: BorderRadius.circular(context.radii.pill),
              ),
            ),
          ),
      ],
    );
  }
}
