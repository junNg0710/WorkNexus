import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_context_menu.dart';
import '../../../../core/widgets/app_icon_button.dart';
import '../../../../core/widgets/app_popup_card.dart';
import '../../../../l10n/app_localizations.dart';
import '../list/zentao_list_display_panel.dart';
import '../providers/zentao_card_extras_provider.dart';
import 'zentao_display_rows.dart';

/// The eye in a ZenTao page's toolbar. On the board: what the cards show
/// besides what they always do, each turned on or off. On the list: how its
/// rows are grouped and which columns show. The popover stays open, so
/// several can be flipped in a row.
class ZenTaoDisplayButton extends ConsumerStatefulWidget {
  const ZenTaoDisplayButton({
    super.key,
    required this.bugs,
    this.list = false,
    this.room = 0,
  });

  /// The bug page, else the task page (whose cards also have a parent and
  /// the hours left to show).
  final bool bugs;

  /// The List view, at [room] wide (the page's width).
  final bool list;
  final double room;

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
      menuChildren: [
        AppPopupCard(
          padding: EdgeInsets.all(context.spacing.xs),
          child: IntrinsicWidth(
            child: widget.list
                ? ZenTaoListDisplayPanel(bugs: widget.bugs, room: widget.room)
                : _CardExtrasPanel(extras: extras),
          ),
        ),
      ],
      builder: (context, menu, _) => AppIconButton(
        icon: LucideIcons.eye300,
        tooltip: l.boardDisplay,
        onPressed: () => menu.isOpen ? menu.close() : menu.open(),
      ),
    );
  }
}

class _CardExtrasPanel extends ConsumerWidget {
  const _CardExtrasPanel({required this.extras});

  final List<ZenTaoCardExtra> extras;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppL10n.of(context);
    final on = ref.watch(zentaoCardExtrasProvider);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ZenTaoDisplayHeading(l.boardShowOnCards),
        for (final extra in extras)
          ZenTaoDisplayItem(
            label: switch (extra) {
              ZenTaoCardExtra.assignee => l.boardShowAssignee,
              ZenTaoCardExtra.parent => l.boardShowParent,
              ZenTaoCardExtra.hoursLeft => l.boardShowHoursLeft,
              ZenTaoCardExtra.updated => l.boardShowUpdated,
            },
            checked: on.contains(extra),
            onTap: () =>
                ref.read(zentaoCardExtrasProvider.notifier).flip(extra),
          ),
      ],
    );
  }
}
