import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/navigation/navigation_providers.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_count_badge.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/usecases/derive_board_facets.dart';
import '../providers/board_providers.dart';
import 'filter_facet_groups.dart';
import 'filter_generic_groups.dart';
import 'filter_popover_look.dart';
import 'saved_filters_section.dart';

/// The advanced-filter dropdown. Saved presets sit on top, then the board's own
/// groups: context-aware — ZenTao bug/task boards (and the GitLab MR board) show
/// data-derived facet groups, the generic board/list show the cross-provider
/// groups (provider/account/project/status/priority).
class FilterPopover extends ConsumerWidget {
  const FilterPopover({
    super.key,
    this.statusOption,
    this.catalog,
    this.onPick,
  });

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
    final section = ref.watch(
      appNavProvider.select((s) => s.currentLocation?.section.value),
    );
    final usesFacetFilters =
        section == 'zentao.bugs' ||
        section == 'zentao.tasks' ||
        ref.watch(usesFacetFiltersProvider);
    final flat = FilterPopoverLook.flatOf(context);
    return _PopoverShell(
      flat: flat,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // The 2.0 popover opens on its saved filters, the reset beside
          // their heading.
          if (!flat) ...[
            const _PopoverHeader(),
            SizedBox(height: context.spacing.lg),
          ],
          const SavedFiltersSection(),
          if (usesFacetFilters)
            FacetFilterGroups(
              statusOption: statusOption,
              catalog: catalog,
              onPick: onPick,
            )
          else
            const GenericFilterGroups(),
        ],
      ),
    );
  }
}

/// The popover's title, how many filters are on, and the reset.
class _PopoverHeader extends ConsumerWidget {
  const _PopoverHeader();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppL10n.of(context);
    final filter = ref.watch(filterStateProvider);
    final count = filter.activeTokenCount;
    return Row(
      children: [
        Text(
          l.filters,
          style: context.typography.bodySmStrong.copyWith(
            color: context.colors.textPrimary,
          ),
        ),
        if (count > 0) ...[
          SizedBox(width: context.spacing.sm),
          AppCountBadge(count, active: true),
        ],
        const Spacer(),
        AppButton.textNeutral(
          size: AppButtonSize.small,
          icon: LucideIcons.rotateCcw300,
          isDisabled: !filter.hasActiveFilters,
          onPressed: ref.read(filterStateProvider.notifier).clearAll,
          child: Text(l.filtersClearAll),
        ),
      ],
    );
  }
}

/// The popover's width, and the most height it takes; it leaves
/// [_kWindowReserve] of the window for the toolbar above it and a margin,
/// but never shrinks below [_kMinHeight].
const _kWidth = 440.0;
const _kMaxHeight = 720.0;
const _kMinHeight = 320.0;
const _kWindowReserve = 160.0;

class _PopoverShell extends StatelessWidget {
  const _PopoverShell({required this.child, required this.flat});
  final Widget child;
  final bool flat;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = BorderRadius.circular(context.radii.lg);
    // As tall as the window allows below the toolbar: long facet groups
    // (assignees, reporters) then scroll less.
    final maxHeight = math.min(
      _kMaxHeight,
      MediaQuery.sizeOf(context).height - _kWindowReserve,
    );
    return Container(
      width: _kWidth,
      constraints: BoxConstraints(maxHeight: math.max(maxHeight, _kMinHeight)),
      decoration: BoxDecoration(
        color: flat ? c.card : c.surface,
        borderRadius: radius,
        border: Border.all(color: flat ? c.border : c.borderStrong),
        boxShadow: [
          BoxShadow(
            color: c.scrim.withValues(alpha: 0.22),
            blurRadius: 40,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      // The content is padded inside the scroll view, so the (platform)
      // scrollbar runs along the popover's own right edge rather than inside
      // the padding.
      child: ClipRRect(
        borderRadius: radius,
        child: SingleChildScrollView(
          padding: flat
              ? EdgeInsets.all(context.spacing.xl2)
              : EdgeInsets.fromLTRB(
                  context.spacing.xl2,
                  context.spacing.xl,
                  context.spacing.xl2,
                  context.spacing.xl2,
                ),
          child: child,
        ),
      ),
    );
  }
}
