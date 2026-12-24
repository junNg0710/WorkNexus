import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_borders.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_count_badge.dart';
import '../../../../core/widgets/hover_surface.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/usecases/derive_board_facets.dart';
import '../providers/board_providers.dart';
import 'filter_facet_groups.dart';
import 'filter_popover_anchor.dart';
import 'filter_popover_look.dart';

/// The toolbar's Filters button with its advanced-filter popover; renders
/// nothing when the board has nothing to filter by.
class FiltersButton extends ConsumerWidget {
  const FiltersButton({
    super.key,
    this.compact = false,
    this.statusOption,
    this.catalog,
    this.onPick,
    this.flat = false,
    this.peopleNote,
  });

  /// Leaves the label off (a narrow toolbar).
  final bool compact;

  /// The 2.0 look: an outline on the page, the label in full ink, and the
  /// popover's own 2.0 look (see [FilterPopoverLook]).
  final bool flat;

  /// See [FilterPopoverLook.peopleNote].
  final String? peopleNote;

  /// How a facet status option is drawn (see [FacetFilterGroups.statusOption]).
  final FacetStatusOption? statusOption;

  /// Every choice of each dimension, from the tool that owns the board (see
  /// [BoardFacetCatalog]); without it the options are what the tickets carry.
  final BoardFacetCatalog? catalog;

  /// Called after each option the user picks or drops — the owning board
  /// moves to its All view, so a filter applies to every ticket.
  final VoidCallback? onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(filterHasGroupsProvider)) return const SizedBox.shrink();
    final count = ref.watch(
      filterStateProvider.select((f) => f.activeTokenCount),
    );
    return FilterPopoverAnchor(
      statusOption: statusOption,
      catalog: catalog,
      onPick: onPick,
      flat: flat,
      peopleNote: peopleNote,
      child: _FiltersButtonFace(
        count: count,
        compact: compact,
        flat: flat,
        onTap: () => ref.read(advFilterOpenProvider.notifier).update((v) => !v),
      ),
    );
  }
}

class _FiltersButtonFace extends StatelessWidget {
  const _FiltersButtonFace({
    required this.count,
    required this.onTap,
    required this.compact,
    required this.flat,
  });

  final int count;
  final VoidCallback onTap;
  final bool compact;
  final bool flat;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = context.spacing;
    final l = AppL10n.of(context);
    final active = count > 0;
    final color = active ? c.accent : (flat ? c.textPrimary : c.textSecondary);
    return HoverSurface(
      onTap: onTap,
      height: context.sizes.controlMd,
      padding: EdgeInsets.symmetric(horizontal: compact ? s.md : s.lg),
      color: active ? c.selectionFill : (flat ? null : c.surface),
      borderRadius: BorderRadius.circular(context.radii.md),
      border: flat ? Border.all(color: c.borderStrong) : context.cardBorder,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            active ? LucideIcons.funnel500 : LucideIcons.funnel300,
            size: context.sizes.iconMd,
            color: color,
          ),
          if (!compact) ...[
            SizedBox(width: s.sm),
            Text(
              l.filters,
              style:
                  (flat ? context.typography.body : context.typography.bodySm)
                      .copyWith(fontWeight: FontWeight.w500, color: color),
            ),
          ],
          if (active) ...[
            SizedBox(width: s.sm),
            AppCountBadge(count, active: true),
          ],
        ],
      ),
    );
  }
}
