import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/util/image_decode_size.dart';
import '../../domain/entities/link_preview.dart';
import 'link_preview_lines.dart';

/// What a web page says of itself, with its picture in a square at the end;
/// its address when it says nothing.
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

  @override
  Widget build(BuildContext context) {
    final side = math.max(
      context.sizes.linkPreview,
      LinkPreviewLines.heightOf(context) + 2 * context.spacing.md,
    );
    final image = preview?.imageUrl;
    return SizedBox(
      height: side,
      child: Row(
        children: [
          Expanded(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: context.spacing.xl),
              child: loading
                  ? const LinkPreviewSkeleton(widths: [0.3, 0.8, 0.6])
                  : LinkPreviewLines(
                      title: preview?.title ?? url,
                      description: preview?.description,
                    ),
            ),
          ),
          if (image != null)
            SizedBox.square(
              dimension: side,
              child: CachedNetworkImage(
                imageUrl: image,
                fit: BoxFit.cover,
                // A page's share image is often 1200 px wide; this tile is a
                // small square.
                memCacheWidth: coverDecodeWidth(context, side),
                errorWidget: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
        ],
      ),
    );
  }
}
