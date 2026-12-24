import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_borders.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/chat_preview_colors.dart';
import '../../../../core/theme/contrast.dart';
import 'chat_privacy_mask.dart';
import 'preview_ink.dart';

/// The card a preview is in. It hangs on what is above it, so its top corners
/// are square, and the bottom ones too unless it is the [last].
class PreviewFrame extends StatelessWidget {
  const PreviewFrame({super.key, required this.last, required this.child});

  final bool last;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final ink = PreviewInk.of(context);
    final line = context.borders.hairline;
    final radius = last ? ink.radius ?? context.radii.md : 0.0;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: ink.fill,
        border: Border.all(color: ink.border, width: line),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(radius)),
      ),
      // Within the line, which a picture would otherwise cover at the corner.
      child: ClipRRect(
        borderRadius: BorderRadius.vertical(
          bottom: Radius.circular(math.max(0, radius - line)),
        ),
        // The card stays solid under what is faded, as a bubble does.
        child: ChatPrivacyFade(child: child),
      ),
    );
  }
}

/// The strip over a preview that says what it is, which no message has: an
/// [icon], its [name] and quiet facts ([meta]), in the colour of its kind
/// ([tint]) or, for one without a colour of its own, grey; [trailing] at its
/// right end (where a build stands).
class PreviewHeader extends StatelessWidget {
  const PreviewHeader({
    super.key,
    required this.name,
    this.meta = '',
    this.icon,
    this.tint,
    this.trailing,
  });

  final String name;
  final String meta;
  final IconData? icon;
  final Color? tint;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final s = context.spacing;
    final ink = PreviewInk.of(context);
    final brightness = Theme.of(context).brightness;
    final color = tint ?? ink.meta;
    // Let through, for the hover tint of the button it is in to show.
    final fill = color.withValues(
      alpha: ChatPreviewColors.headerShare(brightness),
    );
    final surface = Color.alphaBlend(fill, ink.fill);
    final small = context.typography.bodySm;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          constraints: BoxConstraints(minHeight: context.sizes.previewHeader),
          padding: EdgeInsets.symmetric(horizontal: s.xl, vertical: s.sm),
          color: fill,
          child: Row(
            spacing: s.sm,
            children: [
              if (icon case final icon?)
                Icon(icon, size: context.sizes.iconSm, color: color),
              Flexible(
                flex: meta.isEmpty && trailing == null ? 1 : 0,
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: small.copyWith(
                    color: ink.text,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (meta.isNotEmpty)
                Expanded(
                  child: Text(
                    meta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: small.copyWith(
                      color: readableOn(ink.meta, surface, towards: ink.text),
                    ),
                  ),
                )
              else if (trailing != null)
                const Spacer(),
              ?trailing,
            ],
          ),
        ),
        ColoredBox(
          color: color.withValues(
            alpha: ChatPreviewColors.headerLineShare(brightness),
          ),
          child: SizedBox(height: context.borders.hairline),
        ),
      ],
    );
  }
}
