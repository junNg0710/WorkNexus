import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/navigation/navigation_providers.dart';
import '../../../../core/navigation/ticket_sequence.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/chat_colors.dart';
import '../../../../core/widgets/app_icon_button.dart';
import '../../../../core/widgets/hover_surface.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/value_objects/zentao_list_column.dart';
import '../providers/zentao_selection_providers.dart';
import '../widgets/zentao_select_cell.dart';
import '../widgets/zentao_ticket_menu.dart';
import 'zentao_list_cells.dart';
import 'zentao_list_grid.dart';
import 'zentao_list_title.dart';

/// One ticket in a ZenTao list: a click opens it (⌘/Ctrl-click ticks it),
/// a right-click or the ⋯ brings up its actions. The tick and the ⋯ come up
/// on hover; while tickets are being picked every row shows its tick.
class ZenTaoListRow extends ConsumerWidget {
  const ZenTaoListRow({
    super.key,
    required this.ticket,
    required this.bugs,
    required this.columns,
  });

  final Ticket ticket;
  final bool bugs;
  final List<ZenTaoListColumn> columns;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l = AppL10n.of(context);
    final canvas = context.chatColors.canvas;
    final selection = zentaoSelectionProvider(bugs);
    final ticked = ref.watch(
      selection.select((ids) => ids.contains(ticket.id)),
    );
    final picking = ref.watch(selection.select((ids) => ids.isNotEmpty));
    final current = ref.watch(
      openTicketIdProvider.select((id) => id == ticket.id),
    );
    void toggle() => ref.read(selection.notifier).toggle(ticket.id);
    void open() {
      final keys = HardwareKeyboard.instance;
      if (keys.isMetaPressed || keys.isControlPressed) return toggle();
      ref
          .read(appNavProvider.notifier)
          .openTicket(ticket.id, among: TicketSequence.of(context));
    }

    final base = ticked || current
        ? Color.alphaBlend(context.chatColors.selected, canvas)
        : canvas;
    return HoverRegion(
      cursor: SystemMouseCursors.click,
      builder: (context, hovered, _) {
        // The row's own fill, hover included: the people's faces are cut
        // round in it.
        final fill = hovered ? Color.alphaBlend(c.hoverFill, base) : base;
        return HoverSurface(
          onTap: open,
          onSecondaryTapUp: (details) => showZenTaoTicketMenu(
            context,
            ref,
            details.globalPosition,
            ticket,
          ),
          selected: current,
          color: fill,
          tintOnHover: false,
          constraints: BoxConstraints(minHeight: context.sizes.listRow),
          border: Border(bottom: BorderSide(color: c.border)),
          child: ZenTaoListGridLine(
            columns: columns,
            tick: Visibility.maintain(
              visible: hovered || ticked || picking,
              child: ZenTaoSelectCell(
                checked: ticked,
                label: l.zentaoSelectRow,
                onTap: toggle,
                small: true,
              ),
            ),
            title: ZenTaoListTitle(ticket: ticket, hovered: hovered),
            cells: [
              for (final column in columns)
                ZenTaoListCell(ticket: ticket, column: column, ring: fill),
            ],
            more: Visibility.maintain(
              visible: hovered,
              child: Builder(
                builder: (context) => AppIconButton(
                  icon: LucideIcons.ellipsis300,
                  tooltip: l.ticketMoreActions(ticket.externalKey),
                  size: AppIconButtonSize.small,
                  onPressed: () {
                    final box = context.findRenderObject() as RenderBox?;
                    final at =
                        box?.localToGlobal(Offset(0, box.size.height)) ??
                        Offset.zero;
                    showZenTaoTicketMenu(context, ref, at, ticket);
                  },
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
