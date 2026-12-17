import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_check_mark.dart';
import '../../../../core/widgets/app_context_menu.dart';
import '../../../../core/widgets/app_icon_button.dart';
import '../../../../core/widgets/app_popup_card.dart';
import '../../../../core/widgets/hover_surface.dart';
import '../../../../l10n/app_localizations.dart';
import '../providers/zentao_card_extras_provider.dart';

/// The eye in a ZenTao board's toolbar: what the cards show besides what
/// they always do, each turned on or off. The popover stays open, so several
/// can be flipped in a row.
class ZenTaoDisplayButton extends ConsumerStatefulWidget {
  const ZenTaoDisplayButton({super.key, required this.bugs});

  /// The bug board, else the task board (which also has a parent and the
  /// hours left to show).
  final bool bugs;

  @override
  ConsumerState<ZenTaoDisplayButton> createState() =>
      _ZenTaoDisplayButtonState();
}

class _ZenTaoDisplayButtonState extends ConsumerState<ZenTaoDisplayButton> {
  final _menu = MenuController();

  @override
  Widget build(BuildContext context) {
    final l = AppL10n.of(context);
    final extras = [
      ZenTaoCardExtra.assignee,
      if (!widget.bugs) ...[ZenTaoCardExtra.parent, ZenTaoCardExtra.hoursLeft],
      ZenTaoCardExtra.updated,
    ];
    return MenuAnchor(
      controller: _menu,
      style: appMenuAnchorStyle,
      alignmentOffset: Offset(0, context.spacing.xs),
      menuChildren: [_DisplayPanel(extras: extras)],
      builder: (context, menu, _) => AppIconButton(
        icon: LucideIcons.eye300,
        tooltip: l.boardDisplay,
        onPressed: () => menu.isOpen ? menu.close() : menu.open(),
      ),
    );
  }
}

class _DisplayPanel extends ConsumerWidget {
  const _DisplayPanel({required this.extras});

  final List<ZenTaoCardExtra> extras;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppL10n.of(context);
    final c = context.colors;
    final s = context.spacing;
    final on = ref.watch(zentaoCardExtrasProvider);
    return AppPopupCard(
      padding: EdgeInsets.all(s.xs),
      child: IntrinsicWidth(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.symmetric(horizontal: s.lg, vertical: s.sm),
              child: Text(
                l.boardShowOnCards,
                style: context.typography.bodySm.copyWith(
                  color: c.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            for (final extra in extras)
              HoverSurface(
                onTap: () =>
                    ref.read(zentaoCardExtrasProvider.notifier).flip(extra),
                height: context.sizes.controlMd,
                padding: EdgeInsets.symmetric(horizontal: s.lg),
                borderRadius: BorderRadius.circular(context.radii.sm),
                child: Row(
                  spacing: s.md,
                  children: [
                    AppCheckMark(checked: on.contains(extra), small: true),
                    Text(
                      switch (extra) {
                        ZenTaoCardExtra.assignee => l.boardShowAssignee,
                        ZenTaoCardExtra.parent => l.boardShowParent,
                        ZenTaoCardExtra.hoursLeft => l.boardShowHoursLeft,
                        ZenTaoCardExtra.updated => l.boardShowUpdated,
                      },
                      style: context.typography.body.copyWith(
                        color: c.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
