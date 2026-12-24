import 'package:flutter/material.dart';

import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/markdown_text.dart';
import '../../../../l10n/app_localizations.dart';
import 'detail_section_title.dart';

/// The item body of a GitLab MR / GitHub PR detail: the description markdown
/// under its heading, or a muted placeholder when there's no body — author /
/// branches / dates already live in the header and sidebar.
class ItemDescription extends StatelessWidget {
  const ItemDescription({super.key, required this.ticket});

  final Ticket ticket;

  @override
  Widget build(BuildContext context) {
    final l = AppL10n.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DetailSectionTitle(l.description),
        if (ticket.body.trim().isEmpty)
          Text(
            l.noDescription,
            style: context.typography.body.copyWith(
              color: context.colors.textTertiary,
            ),
          )
        else
          // Selectable, so parts of it can be copied (drag, ⌘C, right-click).
          // Set at the prose size with hover-only link underlines, as the
          // GitLab / GitHub web pages render a description.
          SelectionArea(
            child: MarkdownText(
              ticket.body,
              fontSize: context.typography.prose.fontSize ?? 14,
              underlineLinksOnHover: true,
            ),
          ),
      ],
    );
  }
}
