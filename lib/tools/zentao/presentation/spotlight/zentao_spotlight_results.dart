import 'package:flutter/material.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/detail/presentation/widgets/section_label.dart';
import '../../domain/entities/zentao_search_hit.dart';
import 'zentao_spotlight_row.dart';

/// Spotlight's results, a heading over each kind when [grouped]. [highlight]
/// is the row the keys move; it carries [highlightKey] so the list can scroll
/// it into view. From [serverFrom] on, the rows are what ZenTao's own search
/// found, under a heading of their own.
class ZenTaoSpotlightResults extends StatelessWidget {
  const ZenTaoSpotlightResults({
    super.key,
    required this.hits,
    required this.highlight,
    required this.highlightKey,
    required this.onPick,
    this.grouped = true,
    this.serverFrom,
  });

  final List<ZenTaoSearchHit> hits;
  final int highlight;
  final GlobalKey highlightKey;
  final ValueChanged<ZenTaoSearchHit> onPick;

  /// Headings over each kind; off when a tab already shows one kind.
  final bool grouped;

  final int? serverFrom;

  @override
  Widget build(BuildContext context) {
    final s = context.spacing;
    final l = AppL10n.of(context);
    final children = <Widget>[];
    String? group;
    for (var i = 0; i < hits.length; i++) {
      final hit = hits[i];
      final label = i >= (serverFrom ?? hits.length)
          ? l.spotlightGroupServer
          : _groupOf(l, hit);
      if (grouped && label != group) {
        group = label;
        children.add(
          Padding(
            padding: EdgeInsets.fromLTRB(
              s.md,
              i == 0 ? s.xs : s.xl,
              s.md,
              s.xs,
            ),
            child: SectionLabel(label),
          ),
        );
      }
      children.add(
        ZenTaoSpotlightRow(
          key: i == highlight ? highlightKey : null,
          hit: hit,
          selected: i == highlight,
          onTap: () => onPick(hit),
        ),
      );
    }
    return ListView(
      shrinkWrap: true,
      padding: EdgeInsets.all(s.sm),
      children: children,
    );
  }

  static String _groupOf(AppL10n l, ZenTaoSearchHit hit) => switch (hit) {
    ZenTaoTicketHit() => l.spotlightGroupTickets,
    ZenTaoByIdHit() => l.spotlightGroupLookup,
    ZenTaoPersonHit() => l.spotlightGroupPeople,
    ZenTaoDocHit() => l.spotlightGroupDocs,
    ZenTaoExecutionHit() => l.spotlightGroupExecutions,
    ZenTaoProductHit() => l.spotlightGroupProducts,
    ZenTaoProjectHit() => l.spotlightGroupProjects,
    ZenTaoMessageHit() => l.spotlightGroupMessages,
  };
}
