import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../l10n/app_localizations.dart';

/// Spotlight's search field: a large borderless input led by a search glyph,
/// with a spinner at the end while chat messages are being searched.
class ZenTaoSpotlightField extends StatelessWidget {
  const ZenTaoSpotlightField({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.onChanged,
    required this.searching,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;
  final bool searching;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = context.spacing;
    final style = context.typography.titleLg.copyWith(
      color: c.textPrimary,
      fontWeight: FontWeight.w400,
    );
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: s.xl3, vertical: s.xl),
      child: Row(
        children: [
          Icon(
            LucideIcons.search300,
            size: context.sizes.iconXl,
            color: c.textTertiary,
          ),
          SizedBox(width: s.xl),
          Expanded(
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              autofocus: true,
              onChanged: onChanged,
              style: style,
              cursorColor: c.accent,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration.collapsed(
                hintText: AppL10n.of(context).spotlightPlaceholder,
                hintStyle: style.copyWith(color: c.textTertiary),
              ),
            ),
          ),
          if (searching) ...[
            SizedBox(width: s.md),
            SizedBox.square(
              dimension: context.sizes.iconMd,
              child: CircularProgressIndicator(
                strokeWidth: context.spacing.xxs,
                color: c.textTertiary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
