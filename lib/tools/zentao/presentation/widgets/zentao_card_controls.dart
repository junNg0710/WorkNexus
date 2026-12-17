import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_icon_button.dart';
import '../../../../l10n/app_localizations.dart';
import 'zentao_select_cell.dart';
import 'zentao_ticket_menu.dart';

/// The two buttons that come up in a card's corner: the tick that picks it
/// for a bulk action, and "⋯" with everything else. While tickets are being
/// picked only the tick shows, on every card.
class ZenTaoCardControls extends ConsumerWidget {
  const ZenTaoCardControls({
    super.key,
    required this.ticket,
    required this.ticked,
    required this.picking,
    required this.onTick,
  });

  final Ticket ticket;
  final bool ticked;
  final bool picking;
  final VoidCallback onTick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l = AppL10n.of(context);
    final s = context.spacing;
    final tick = Padding(
      padding: EdgeInsets.symmetric(horizontal: s.xs),
      child: ZenTaoSelectCell(
        checked: ticked,
        label: l.zentaoSelectRow,
        onTap: onTick,
        small: true,
      ),
    );
    if (picking) return tick;
    return Container(
      height: context.sizes.boardFace,
      padding: EdgeInsets.all(s.xxs / 2),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(context.radii.md),
        border: Border.all(color: c.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          tick,
          Builder(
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
        ],
      ),
    );
  }
}
