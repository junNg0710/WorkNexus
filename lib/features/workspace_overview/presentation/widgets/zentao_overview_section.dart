import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/domain/entities/account.dart';
import '../../../../core/theme/app_borders.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/tools/tool_registry_provider.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/badges.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/value_objects/dashboard_item_kind.dart';
import '../providers/dashboard_providers.dart';
import 'dashboard_body.dart';
import 'dashboard_sync_status.dart';

/// A ZenTao account's dashboard on the Overview, as one inset panel: a
/// heading (logo, "ZenTao · account", the way into the user's full lists,
/// sync status) over executions / recent activity. The open work itself is in
/// the list above, with every other tool's. Shows what is stored at once; the
/// assigned work syncs once per session in the background and the dashboard
/// refetches only when stale.
class ZenTaoOverviewSection extends ConsumerWidget {
  const ZenTaoOverviewSection({super.key, required this.account});

  final Account account;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final s = context.spacing;
    final module = ref.watch(toolRegistryProvider)[account.providerType];
    if (module == null) return const SizedBox.shrink();
    // Starts the background sync of the assigned work; one already running
    // for the account (the launch sync) is shared, not repeated.
    ref.watch(myWorkSyncProvider(account.id));
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.surfaceSubtle,
        borderRadius: BorderRadius.circular(context.radii.lg),
        border: Border.fromBorderSide(context.hairlineSide),
      ),
      child: Padding(
        padding: EdgeInsets.all(s.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Heading(account: account),
            SizedBox(height: s.xl),
            DashboardBody(account: account),
          ],
        ),
      ),
    );
  }
}

/// Logo and "ZenTao · account" leading, "All tasks and bugs" and the sync
/// status at the trailing edge — on a line of their own when it is narrow.
class _Heading extends ConsumerWidget {
  const _Heading({required this.account});

  final Account account;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final s = context.spacing;
    final fetchedAt = ref.watch(dashboardProvider(account.id)).value?.fetchedAt;
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: s.lg,
      runSpacing: s.sm,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ProviderBadge(account.providerType, big: true),
            SizedBox(width: s.md),
            Flexible(
              child: Text(
                '${account.providerType.displayName} · ${account.handle}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.typography.titleSm.copyWith(
                  color: c.textPrimary,
                ),
              ),
            ),
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppButton.text(
              size: AppButtonSize.small,
              onPressed: () => ref.read(myWorkTargetProvider.notifier).state = (
                account: account,
                kind: DashboardItemKind.task,
              ),
              child: Text(AppL10n.of(context).overviewAllTasksAndBugs),
            ),
            SizedBox(width: s.sm),
            Flexible(
              child: DashboardSyncStatus(
                account: account,
                fetchedAt: fetchedAt,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
