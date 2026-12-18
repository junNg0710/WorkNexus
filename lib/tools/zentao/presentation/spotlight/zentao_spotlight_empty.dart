import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../l10n/app_localizations.dart';

/// What Spotlight searches, shown before anything is typed.
class ZenTaoSpotlightIntro extends StatelessWidget {
  const ZenTaoSpotlightIntro({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppL10n.of(context);
    return _Note(lines: [l.spotlightIntro, l.spotlightIntroNumber]);
  }
}

/// Nothing matched [query].
class ZenTaoSpotlightNoResults extends StatelessWidget {
  const ZenTaoSpotlightNoResults({super.key, required this.query});

  final String query;

  @override
  Widget build(BuildContext context) =>
      _Note(lines: [AppL10n.of(context).spotlightNoResults(query)]);
}

class _Note extends StatelessWidget {
  const _Note({required this.lines});

  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    final s = context.spacing;
    final style = context.typography.bodySm.copyWith(
      color: context.colors.textTertiary,
    );
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: s.xl3, vertical: s.xl3),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: s.xs,
        children: [for (final line in lines) Text(line, style: style)],
      ),
    );
  }
}
