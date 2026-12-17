import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_context_menu.dart';
import '../../../../core/widgets/app_icon_button.dart';
import '../../../../l10n/app_localizations.dart';
import '../providers/zentao_card_extras_provider.dart';

/// The eye in a ZenTao board's toolbar: what the cards show besides what
/// they always do, each turned on or off.
class ZenTaoDisplayButton extends ConsumerWidget {
  const ZenTaoDisplayButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppL10n.of(context);
    final on = ref.watch(zentaoCardExtrasProvider);
    return AppIconButton(
      outlined: true,
      icon: LucideIcons.eye300,
      tooltip: l.boardDisplay,
      onPressed: () async {
        final box = context.findRenderObject() as RenderBox?;
        final at =
            box?.localToGlobal(
              Offset(0, box.size.height + context.spacing.xs),
            ) ??
            Offset.zero;
        const extras = ZenTaoCardExtra.values;
        final picked = await showAppContextMenu(
          context,
          at: at,
          entries: [
            for (final extra in extras)
              AppMenuEntry(
                label: switch (extra) {
                  ZenTaoCardExtra.assignee => l.boardShowAssignee,
                  ZenTaoCardExtra.parent => l.boardShowParent,
                  ZenTaoCardExtra.hoursLeft => l.boardShowHoursLeft,
                  ZenTaoCardExtra.updated => l.boardShowUpdated,
                },
                checked: on.contains(extra),
              ),
          ],
        );
        if (picked == null) return;
        ref.read(zentaoCardExtrasProvider.notifier).flip(extras[picked]);
      },
    );
  }
}
