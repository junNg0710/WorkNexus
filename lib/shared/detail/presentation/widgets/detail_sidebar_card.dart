import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import 'detail_fields_card.dart';
import 'detail_region_card.dart';
import 'detail_sidebar_section.dart';

/// A merge or pull request's metadata group in the detail sidebar: its
/// editable [sections] in one region card, a hairline between them — the
/// counterpart of a bug's [DetailFieldsCard].
class DetailSidebarCard extends StatelessWidget {
  const DetailSidebarCard({super.key, required this.sections});

  final List<DetailSidebarSection> sections;

  @override
  Widget build(BuildContext context) {
    final s = context.spacing;
    return DetailRegionCard(
      padding: detailSidebarInset(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, section) in sections.indexed) ...[
            if (i > 0)
              Padding(
                padding: EdgeInsets.symmetric(vertical: s.lg),
                child: Divider(
                  height: 1,
                  thickness: 1,
                  color: context.colors.border,
                ),
              ),
            section,
          ],
          SizedBox(height: s.xs),
        ],
      ),
    );
  }
}
