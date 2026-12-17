import 'package:flutter/material.dart';

import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import 'chat_style.dart';
import 'preview_ink.dart';

/// A page's title and, when it has one, its description: a line each.
class LinkPreviewLines extends StatelessWidget {
  const LinkPreviewLines({
    super.key,
    required this.title,
    required this.description,
  });

  final String title;
  final String? description;

  /// How tall both lines are.
  static double heightOf(BuildContext context) {
    final t = context.typography;
    final scale = MediaQuery.textScalerOf(context);
    return [t.bodyStrong, t.secondary].fold(
      0,
      (sum, style) =>
          sum + (scale.scale(style.fontSize!) * kChatLineHeight).ceil(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.typography;
    final ink = PreviewInk.of(context);
    Text line(String text, TextStyle style) => Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style.copyWith(height: kChatLineHeight),
      // As tall whatever fonts the words need, and without any.
      strutStyle: StrutStyle(
        fontSize: style.fontSize,
        height: kChatLineHeight,
        forceStrutHeight: true,
      ),
    );
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        line(
          title,
          t.bodyStrong.copyWith(color: ink.text, fontWeight: FontWeight.w600),
        ),
        if (description case final description?)
          line(description, t.secondary.copyWith(color: ink.meta)),
      ],
    );
  }
}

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
