import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/domain/value_objects/priority.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/semantic.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/usecases/derive_board_facets.dart';
import '../providers/board_providers.dart';
import 'facet_labels.dart';
import 'filter_option_group.dart';
import 'filter_people_block.dart';
import 'filter_popover_look.dart';

/// Data-derived facet groups for the active ZenTao / GitLab-MR board.
///
/// With the owning tool's [catalog] every choice is listed, carried by a loaded
/// ticket or not; without it, what the tickets carry. A group as long as a
/// team (assignees, reviewers) turns into a dropdown ([FilterOptionsGroup]).
class FacetFilterGroups extends ConsumerWidget {
  const FacetFilterGroups({
    super.key,
    this.statusOption,
    this.catalog,
    this.onPick,
  });

  /// Draws a status option the way its tool names and colours that status (a
  /// board column); without it a status shows as its plain name.
  final FacetStatusOption? statusOption;

  /// Every choice of each dimension, from the tool that owns the board (see
  /// [BoardFacetCatalog]); without it the options are what the tickets carry.
  final BoardFacetCatalog? catalog;

  /// Called after each option the user picks or drops — the owning board
  /// moves to its All view, so a filter applies to every ticket.
  final VoidCallback? onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l = AppL10n.of(context);
    final f = ref.watch(filterStateProvider);
    final ctrl = ref.read(filterStateProvider.notifier);
    // The module is picked from the board's side panel (its module tree),
    // not here; its chip under the toolbar still shows and drops it.
    final groups = [
      for (final g in ref.watch(boardFacetsProvider(catalog)).groups)
        if (g.kind != BoardFacetKind.module) g,
    ];

    if (groups.isEmpty) {
      return Text(
        l.noBoardFilters,
        style: context.typography.meta.copyWith(color: c.textTertiary),
      );
    }
    List<FilterChipOption> optionsOf(BoardFacetGroup g) => [
      for (final o in g.options)
        if (g.kind == BoardFacetKind.status && statusOption != null)
          statusOption!(
            context,
            o,
            active: f.zentaoStatuses.contains(o.value),
            onTap: () {
              ctrl.toggleZenTaoStatus(o.value);
              onPick?.call();
            },
          )
        else
          FilterChipOption(
            label: o.label ?? facetLabel(l, g.kind, o.value),
            count: o.count > 0 ? o.count : null,
            active: facetActive(f, g.kind, o.value),
            dotColor: _facetDot(c, g.kind, o.value),
            onTap: () {
              _facetToggle(ctrl, g.kind, o.value);
              onPick?.call();
            },
          ),
    ];
    final people = [
      for (final g in groups)
        if (_people.contains(g.kind)) g,
    ];
    final look = FilterPopoverLook.maybeOf(context);
    final flat = look?.flat ?? false;
    // Two or more people groups are one question (any of them matching), so
    // they share a box where the first of them stood; the 2.0 look keeps
    // each group apart and says so after the first one's name.
    final together = people.length > 1 && !flat;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final g in groups)
          if (together && identical(g, people.first))
            FilterPeopleBlock(
              groups: [
                for (final p in people)
                  (label: facetHeader(l, p.kind), options: optionsOf(p)),
              ],
            )
          else if (!together || !people.contains(g))
            FilterOptionsGroup(
              label: facetHeader(l, g.kind),
              note: flat && people.length > 1 && identical(g, people.first)
                  ? look?.peopleNote
                  : null,
              // A person or module is found by name: a dropdown however few
              // there are. The 2.0 look shows a short list of people as
              // chips too, and turns to the dropdown only past a team's worth.
              dropdownThreshold:
                  !flat &&
                      (_people.contains(g.kind) ||
                          g.kind == BoardFacetKind.module)
                  ? 0
                  : 8,
              options: optionsOf(g),
            ),
      ],
    );
  }
}

/// The groups that pick people; a ticket passes them when any one matches (see
/// `FilterTickets`).
const _people = {
  BoardFacetKind.assignee,
  BoardFacetKind.resolvedBy,
  BoardFacetKind.openedBy,
};

/// Builds a status facet option as the tool that owns the board shows it: named
/// and coloured like its board column (the table's Status cell).
typedef FacetStatusOption =
    FilterChipOption Function(
      BuildContext context,
      BoardFacetOption option, {
      required bool active,
      required VoidCallback onTap,
    });

Color? _facetDot(AppColors c, BoardFacetKind kind, String value) =>
    switch (kind) {
      BoardFacetKind.severity => severityColor(c, int.tryParse(value)),
      BoardFacetKind.priority => priorityColor(
        c,
        Priority.values.byName(value),
      ),
      _ => null,
    };

void _facetToggle(FilterController ctrl, BoardFacetKind kind, String value) {
  switch (kind) {
    case BoardFacetKind.status:
      ctrl.toggleZenTaoStatus(value);
    case BoardFacetKind.resolvedBy:
      ctrl.toggleResolver(value);
    case BoardFacetKind.openedBy:
      ctrl.toggleReporter(value);
    case BoardFacetKind.confirmed:
      ctrl.toggleConfirmation(value);
    case BoardFacetKind.assignee:
      ctrl.toggleAssignee(value);
    case BoardFacetKind.reviewer:
      ctrl.toggleReviewer(value);
    case BoardFacetKind.severity:
      ctrl.toggleSeverity(int.tryParse(value) ?? -1);
    case BoardFacetKind.priority:
      ctrl.togglePriority(Priority.values.byName(value));
    case BoardFacetKind.bugType:
      ctrl.toggleBugType(value);
    case BoardFacetKind.resolution:
      ctrl.toggleResolution(value);
    case BoardFacetKind.module:
      ctrl.toggleModule(value);
  }
}
