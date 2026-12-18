import 'package:flutter/material.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../l10n/app_localizations.dart';
import 'zentao_pane_rows.dart';

/// A ZenTao page's Recent in its side pane: the products or executions
/// opened lately ([rows]) under their heading, spaced like Modules below;
/// nothing at all while there are none.
class ZenTaoRecentSection extends StatelessWidget {
  const ZenTaoRecentSection({super.key, required this.rows});

  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: context.spacing.xl),
        ZenTaoPaneHeading(AppL10n.of(context).recent),
        ...rows,
      ],
    );
  }
}
