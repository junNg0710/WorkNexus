import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/domain/entities/account.dart';
import '../../core/navigation/navigation_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/tools/tool_module.dart';
import '../../core/widgets/app_context_menu.dart';
import '../../core/widgets/hover_surface.dart';

/// The title-bar crumb naming the account on screen when a tool has more
/// than one: a small menu of its [accounts], the one on screen checked.
/// Picking another keeps the place ([section]), e.g. Bugs stays Bugs.
class AccountCrumbMenu extends ConsumerWidget {
  const AccountCrumbMenu({
    super.key,
    required this.account,
    required this.accounts,
    required this.module,
    required this.section,
  });

  final Account account;

  /// The tool's accounts, in the order the app lists them.
  final List<Account> accounts;
  final ToolModule module;
  final SectionId section;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final s = context.spacing;
    return HoverSurface(
      onTap: () => _open(context, ref),
      borderRadius: BorderRadius.circular(context.radii.sm),
      padding: EdgeInsets.symmetric(horizontal: s.xs, vertical: s.none),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: s.xxs,
        children: [
          Text(
            account.handle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.typography.bodySm.copyWith(color: c.textSecondary),
          ),
          Icon(
            LucideIcons.chevronDown300,
            size: context.sizes.iconSm,
            color: c.textTertiary,
          ),
        ],
      ),
    );
  }

  Future<void> _open(BuildContext context, WidgetRef ref) async {
    final box = context.findRenderObject() as RenderBox?;
    final at =
        box?.localToGlobal(Offset(0, box.size.height + context.spacing.xs)) ??
        Offset.zero;
    final picked = await showAppContextMenu(
      context,
      at: at,
      entries: [
        for (final a in accounts)
          AppMenuEntry(label: a.handle, checked: a.id == account.id),
      ],
    );
    if (picked == null || !context.mounted) return;
    final next = accounts[picked];
    if (next.id == account.id) return;
    ref.read(appNavProvider.notifier)
      ..selectAccount(next.id)
      ..selectSection(section, sections: module.sections);
  }
}
