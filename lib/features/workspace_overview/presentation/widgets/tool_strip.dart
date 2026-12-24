import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/domain/entities/account.dart';
import '../../../../core/navigation/navigation_providers.dart';
import '../../../../core/theme/app_borders.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/tools/tool_module.dart';
import '../../../../core/tools/tool_registry_provider.dart';
import '../../../../core/widgets/badges.dart';
import '../../../../core/widgets/hover_surface.dart';
import '../../../../l10n/app_localizations.dart';

/// The workspace's connected tools as one line of chips, each opening its
/// account: a way in that leaves the page to the work itself.
class ToolStrip extends ConsumerWidget {
  const ToolStrip({super.key, required this.accounts});

  final List<Account> accounts;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final registry = ref.watch(toolRegistryProvider);
    return Wrap(
      spacing: context.spacing.md,
      runSpacing: context.spacing.md,
      children: [
        for (final account in accounts)
          if (registry[account.providerType] case final module?)
            ToolChip(account: account, module: module),
      ],
    );
  }
}

/// One tool account: its badge, name and handle. The tooltip adds what the
/// tool is for and its counts.
class ToolChip extends ConsumerWidget {
  const ToolChip({super.key, required this.account, required this.module});

  final Account account;
  final ToolModule module;

  /// Keeps a long handle from taking the whole line.
  static const double _maxHandleWidth = 160;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final s = context.spacing;
    final t = context.typography;
    final l = AppL10n.of(context);
    final metrics = ref.watch(module.metrics(account)).value;
    final role = module.roleLabel(l);
    return Tooltip(
      message: [
        if (role.isNotEmpty) role,
        if (metrics != null) ...[
          '${metrics.primaryLabel(l)}: ${metrics.primaryCount}',
          if ((metrics.secondaryLabel, metrics.secondaryCount) case (
            final label?,
            final count?,
          ))
            '${label(l)}: $count',
        ],
      ].join('\n'),
      child: HoverSurface(
        onTap: () => ref
            .read(appNavProvider.notifier)
            .selectAccount(account.id, module: module),
        color: c.surface,
        border: Border.fromBorderSide(context.hairlineSide),
        borderRadius: BorderRadius.circular(context.radii.md),
        padding: EdgeInsets.symmetric(horizontal: s.lg, vertical: s.sm),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ProviderBadge(account.providerType),
            SizedBox(width: s.sm),
            Text(
              account.providerType.displayName,
              style: t.bodySmStrong.copyWith(color: c.textPrimary),
            ),
            SizedBox(width: s.sm),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _maxHandleWidth),
              child: Text(
                account.handle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.caption.copyWith(color: c.textTertiary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
