import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/chat_colors.dart';
import '../../../../core/util/image_decode_size.dart';
import 'chat_labels.dart';

/// The small square before a link: the page's own picture, with a play mark
/// on a video's; else [icon], or the first letter of the site.
class ChatLinkThumb extends StatelessWidget {
  const ChatLinkThumb({super.key, required this.url, this.imageUrl, this.icon});

  final String url;
  final String? imageUrl;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final side = context.sizes.chatLinkThumb;
    final icon = this.icon;
    final site = chatLinkSite(url);
    final plain = Center(
      child: icon != null
          ? Icon(icon, size: context.sizes.iconLg, color: c.textSecondary)
          : Text(
              site.isEmpty ? '?' : site[0].toUpperCase(),
              style: context.typography.subtitle.copyWith(
                color: c.textSecondary,
              ),
            ),
    );
    final image = imageUrl;
    final uri = Uri.tryParse(url);
    return ExcludeSemantics(
      child: Container(
        width: side,
        height: side,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: context.chatColors.inset,
          borderRadius: BorderRadius.circular(context.radii.md),
        ),
        child: image == null
            ? plain
            : Stack(
                fit: StackFit.expand,
                children: [
                  CachedNetworkImage(
                    imageUrl: image,
                    fit: BoxFit.cover,
                    memCacheWidth: coverDecodeWidth(context, side),
                    errorWidget: (_, _, _) => plain,
                  ),
                  if (uri != null && isYouTubeLink(uri))
                    ColoredBox(
                      color: c.scrim.withValues(alpha: 0.4),
                      child: Icon(
                        LucideIcons.play300,
                        size: context.sizes.iconMd,
                        color: c.onScrim,
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}
