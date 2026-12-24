import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/di/providers.dart';
import '../../../../core/domain/value_objects/provider_type.dart';
import '../../../../core/navigation/ticket_sequence.dart';
import '../../../../core/theme/app_borders.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_state_view.dart';
import '../../../../core/widgets/badges.dart';
import '../../../../l10n/app_localizations.dart';
import '../providers/dashboard_providers.dart';
import '../providers/overview_providers.dart';
import 'assigned_work_group.dart';

/// Everything that waits for the user, from every tool of the workspace, in
/// one card: overdue, due today, waiting for their review, then the rest.
class AssignedWorkList extends ConsumerWidget {
  const AssignedWorkList({super.key});

  /// Below this width a row keeps its title and deadline only.
  static const double _fullRowWidth = 640;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final groups = ref.watch(assignedWorkGroupsProvider);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(context.radii.lg),
        border: Border.fromBorderSide(context.hairlineSide),
      ),
      child: groups.isEmpty
          ? const _NothingAssigned()
          : TicketSequence(
              ids: [
                for (final g in groups)
                  for (final item in g.items) item.ticketId,
              ],
              child: LayoutBuilder(
                builder: (context, box) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, group) in groups.indexed) ...[
                      if (i > 0) Divider(height: 1, color: c.border),
                      AssignedWorkGroupSection(
                        key: ValueKey(group.urgency),
                        group: group,
                        compact: box.maxWidth < _fullRowWidth,
                      ),
                    ],
                  ],
                ),
              ),
            ),
    );
  }
}

/// No rows: the first load is still running, it failed, or there is indeed
/// nothing to do.
class _NothingAssigned extends ConsumerWidget {
  const _NothingAssigned();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.spacing;
    final zentao = [
      for (final a in ref.watch(workspaceAccountsProvider))
        if (a.providerType == ProviderType.zentao) a.id,
    ];
    final syncs = [for (final id in zentao) ref.watch(myWorkSyncProvider(id))];
    if (ref.watch(ticketsProvider).isLoading ||
        syncs.any((sync) => sync.isLoading)) {
      return Padding(
        padding: EdgeInsets.all(s.xl),
        child: Column(
          children: [
            for (var i = 0; i < 3; i++)
              Padding(
                padding: EdgeInsets.symmetric(vertical: s.xs),
                child: SkeletonBox(height: s.xl6),
              ),
          ],
        ),
      );
    }
    if (syncs.any((sync) => sync.hasError)) {
      return AppStateView.error(
        compact: true,
        onRetry: () {
          for (final id in zentao) {
            ref.read(myWorkSyncProvider(id).notifier).refresh();
          }
        },
      );
    }
    return AppStateView.empty(
      compact: true,
      icon: LucideIcons.circleCheck300,
      title: AppL10n.of(context).noAssignedWork,
    );
  }
}
