import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/providers.dart';
import '../../../../core/domain/entities/provider_entity.dart';
import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/navigation/navigation_providers.dart';
import '../../../../core/navigation/ticket_sequence.dart';
import '../../../../core/settings/app_settings.dart';
import '../../../../core/theme/app_borders.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/hover_surface.dart';
import '../../../../shared/board/presentation/providers/board_providers.dart';
import '../providers/zentao_card_extras_provider.dart';
import '../providers/zentao_selection_providers.dart';
import 'zentao_card_controls.dart';
import 'zentao_card_footer.dart';
import 'zentao_card_parent.dart';
import 'zentao_card_top_line.dart';
import 'zentao_formatters.dart';
import 'zentao_ticket_menu.dart';

/// A ZenTao bug's or task's card on its board: its number, severity and
/// priority; the title, its bracketed tags greyed; when it is due, how far
/// its subtasks are, or why a bug was not fixed; and its people as faces.
/// The Display menu adds a few more ([ZenTaoCardExtra]).
///
/// Its corner holds the tick that picks it for a bulk action and "⋯" with
/// everything else, shown on hover over whatever is there, so nothing moves.
/// Cmd/Ctrl-click ticks it too; a right-click opens the "⋯" menu.
class ZenTaoBoardCard extends ConsumerWidget {
  const ZenTaoBoardCard(this.ticket, {super.key});

  final Ticket ticket;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final s = context.spacing;
    final wsColorValue = ref.watch(
      lookupsProvider.select((l) {
        final account = l.accounts[ticket.accountId];
        return account == null
            ? null
            : l.workspaces[account.workspaceId]?.colorValue;
      }),
    );
    final wsColor = wsColorValue == null
        ? c.workspaceFallback
        : Color(wsColorValue);
    final tint = ref.watch(appSettingsProvider.select((s) => s.companyTint));
    final selected = ref.watch(
      openTicketIdProvider.select((id) => id == ticket.id),
    );
    final pending = ref.watch(
      ticketActionPendingProvider.select((ids) => ids.contains(ticket.id)),
    );
    final showParent = ref.watch(
      zentaoCardExtrasProvider.select(
        (e) => e.contains(ZenTaoCardExtra.parent),
      ),
    );
    final (title, tags) = ZenTaoFormatters.extractTags(ticket.title);
    final border = context.borders.showOutline
        ? Border.all(color: c.border)
        : null;
    final selection = zentaoSelectionProvider(
      (ticket.externalType ?? '').toLowerCase() == 'bug',
    );
    final ticked = ref.watch(
      selection.select((ids) => ids.contains(ticket.id)),
    );
    final picking = ref.watch(selection.select((ids) => ids.isNotEmpty));
    // A card stands on its column: the open one in the selection tint.
    final fill = c.tileFill(wsColor, enabled: tint, selected: selected);
    // The number line's chips carry room of their own above them.
    final padding = s.cardPadding.copyWith(top: s.cardPadding.top - s.xxs);
    void toggle() => ref.read(selection.notifier).toggle(ticket.id);
    void open() {
      final keys = HardwareKeyboard.instance;
      if (keys.isMetaPressed || keys.isControlPressed) return toggle();
      ref
          .read(appNavProvider.notifier)
          .openTicket(ticket.id, among: TicketSequence.of(context));
    }

    final style = context.typography.boardCardTitle;
    return Opacity(
      opacity: pending ? 0.48 : 1,
      child: HoverRegion(
        builder: (context, hovered, _) => HoverSurface(
          onTap: pending ? null : open,
          onSecondaryTapUp: (details) => showZenTaoTicketMenu(
            context,
            ref,
            details.globalPosition,
            ticket,
          ),
          selected: selected,
          color: fill,
          borderRadius: BorderRadius.circular(context.radii.card),
          border: selected || ticked ? Border.all(color: c.accent) : border,
          hoverBorder: border == null
              ? null
              : Border.all(color: c.borderStrong),
          // An outlined card answers with its outline alone, as in the
          // design; that also keeps the ring cut round each face the card's
          // own colour. With no outline the fill takes the hover tint.
          tintOnHover: border == null,
          padding: padding,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: s.sm,
                children: [
                  ZenTaoCardTopLine(ticket),
                  Text.rich(
                    TextSpan(
                      children: [
                        if (tags.isNotEmpty)
                          TextSpan(
                            text: '${tags.map((t) => '[$t]').join()} ',
                            style: style.copyWith(
                              color: c.textSecondary,
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                        TextSpan(text: title),
                      ],
                    ),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: style.copyWith(color: c.textPrimary),
                  ),
                  if (showParent)
                    if (ticket.providerEntity case ZenTaoTaskEntity(
                      :final parentId?,
                      :final parentName,
                    ))
                      ZenTaoCardParent(
                        accountId: ticket.accountId,
                        parentId: parentId,
                        parentName: parentName,
                      ),
                  ZenTaoCardFooter(ticket: ticket, ring: fill),
                ],
              ),
              if (hovered || ticked || picking)
                // In the card's corner, a step in from its edges.
                Positioned(
                  top: s.sm - padding.top,
                  right: s.sm - padding.right,
                  child: ZenTaoCardControls(
                    ticket: ticket,
                    ticked: ticked,
                    picking: picking,
                    onTick: toggle,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
