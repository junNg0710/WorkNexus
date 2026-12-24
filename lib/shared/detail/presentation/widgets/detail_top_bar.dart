import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/platform/open_external.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_context_menu.dart';
import '../../../../core/widgets/app_icon_button.dart';
import '../../../../l10n/app_localizations.dart';
import 'detail_back_button.dart';
import 'detail_header_more_button.dart';
import 'detail_pin_button.dart';
import 'detail_step_buttons.dart';

/// The first row of every ticket detail — bug, task, issue, merge or pull
/// request alike: the way through the tickets (back, previous / next) and
/// [place], where this one lives, on the left; on the right edit, open in
/// browser, the one "⋯" menu, pin and close.
class DetailTopBar extends StatelessWidget {
  const DetailTopBar({
    super.key,
    required this.ticket,
    required this.place,
    required this.onClose,
    this.onEdit,
    this.menu = const [],
  });

  final Ticket ticket;

  /// Where the ticket lives (workspace / ref, or repository / ref).
  final Widget place;
  final VoidCallback onClose;

  /// Opens the ticket's editor; no Edit button without it.
  final VoidCallback? onEdit;

  /// The ticket's own actions, listed in the "⋯" menu below the standard
  /// ones (refresh, copy title, copy link).
  final List<AppMenuAction> menu;

  @override
  Widget build(BuildContext context) {
    final l = AppL10n.of(context);
    final url = ticket.url ?? '';
    final gap = SizedBox(width: context.spacing.md);
    return Row(
      children: [
        const DetailBackButton(),
        const DetailStepButtons(),
        Expanded(child: place),
        SizedBox(width: context.spacing.lg),
        if (onEdit != null) ...[
          AppIconButton(
            outlined: true,
            icon: LucideIcons.pencil300,
            tooltip: l.edit,
            onPressed: onEdit,
          ),
          gap,
        ],
        if (url.isNotEmpty) ...[
          AppIconButton(
            outlined: true,
            icon: LucideIcons.squareArrowOutUpRight300,
            tooltip: l.openInBrowser,
            onPressed: () => openLinkExternally(url, inApp: false),
          ),
          gap,
        ],
        DetailHeaderMoreButton(ticket: ticket, actions: menu),
        gap,
        const DetailPinButton(),
        AppIconButton(
          outlined: true,
          icon: LucideIcons.x300,
          tooltip: l.close,
          onPressed: onClose,
        ),
      ],
    );
  }
}
