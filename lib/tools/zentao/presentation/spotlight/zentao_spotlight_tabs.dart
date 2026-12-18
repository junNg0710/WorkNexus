import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_borders.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/hover_surface.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/value_objects/zentao_search_kind.dart';
import '../providers/zentao_spotlight_providers.dart';
import '../providers/zentao_spotlight_view_providers.dart';

/// The kinds of result under Spotlight's field — All, then each kind found,
/// with how many — to narrow the list to one kind: text tabs on a strip of
/// their own, the picked one underlined. Tab / Shift+Tab step through them
/// too (see `ZenTaoSpotlightDialog`).
class ZenTaoSpotlightTabs extends ConsumerWidget {
  const ZenTaoSpotlightTabs({super.key, required this.onPick});

  final ValueChanged<ZenTaoSearchKind?> onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.spacing;
    final l = AppL10n.of(context);
    final results = ref.watch(zentaoSpotlightResultsProvider);
    final messages = ref.watch(zentaoSpotlightMessagesProvider).value?.hits;
    final server = ref.watch(zentaoSpotlightServerCountProvider);
    final picked = ref.watch(zentaoSpotlightTabProvider);
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: s.xl),
      decoration: BoxDecoration(border: Border(bottom: context.hairlineSide)),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final kind in ref.watch(zentaoSpotlightTabsProvider))
              _Tab(
                label: _label(l, kind),
                active: kind == picked,
                onTap: () => onPick(kind),
                count: switch (kind) {
                  null => null,
                  ZenTaoSearchKind.messages => messages?.length,
                  ZenTaoSearchKind.server => server,
                  // Only look-ups for a typed number: nothing to count.
                  _ when results.of(kind).isEmpty => null,
                  _ => results.of(kind).length,
                },
              ),
          ],
        ),
      ),
    );
  }

  static String _label(AppL10n l, ZenTaoSearchKind? kind) => switch (kind) {
    null => l.spotlightTabAll,
    ZenTaoSearchKind.tickets => l.spotlightGroupTickets,
    ZenTaoSearchKind.people => l.spotlightGroupPeople,
    ZenTaoSearchKind.docs => l.spotlightGroupDocs,
    ZenTaoSearchKind.executions => l.spotlightGroupExecutions,
    ZenTaoSearchKind.products => l.spotlightGroupProducts,
    ZenTaoSearchKind.projects => l.spotlightGroupProjects,
    ZenTaoSearchKind.messages => l.spotlightGroupMessages,
    ZenTaoSearchKind.server => l.spotlightGroupServer,
  };
}

/// One tab: its label and count, underlined in the accent when [active].
class _Tab extends StatelessWidget {
  const _Tab({
    required this.label,
    required this.active,
    required this.onTap,
    this.count,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = context.spacing;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: active ? c.accent : Colors.transparent,
            width: context.borders.thick,
          ),
        ),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: s.xs),
        child: HoverSurface(
          onTap: onTap,
          selected: active,
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(context.radii.sm),
          padding: EdgeInsets.symmetric(horizontal: s.md, vertical: s.xs),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: s.sm,
            children: [
              Text(
                label,
                style: context.typography.bodySm.copyWith(
                  color: active ? c.textPrimary : c.textSecondary,
                  fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
              if (count case final n?)
                Text(
                  '$n',
                  style: context.typography.caption.copyWith(
                    color: active ? c.accent : c.textTertiary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
