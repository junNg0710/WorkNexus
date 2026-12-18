import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/navigation/navigation_providers.dart';
import '../../../../core/navigation/ticket_editor_route.dart';
import '../../../../core/platform/open_external.dart';
import '../../../../core/theme/app_borders.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_icon_button.dart';
import '../../../../core/widgets/app_snack.dart';
import '../../../../core/widgets/zentao_kind_icon.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/detail/presentation/widgets/detail_back_button.dart';
import '../../../../shared/detail/presentation/widgets/detail_layout_toggle_button.dart';
import '../../../../shared/detail/presentation/widgets/detail_pin_button.dart';
import '../../../../shared/detail/presentation/widgets/detail_step_buttons.dart';
import 'zentao_detail_menu_button.dart';

/// The bar over a ZenTao bug's or task's page: back, previous / next through
/// the list it was opened from, what it is (a tap copies its ID), then edit,
/// open in the browser, the "⋯" menu, the layout switch, pin and close — the
/// way through the tickets and the pin as on every other ticket page.
class ZenTaoDetailTopBar extends ConsumerWidget {
  const ZenTaoDetailTopBar({super.key, required this.ticket, this.onClose});

  final Ticket ticket;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final s = context.spacing;
    final l = AppL10n.of(context);
    final url = ticket.url ?? '';
    final edit = _editRoute(ticket);
    return Material(
      color: c.card,
      shape: Border(bottom: context.hairlineSide),
      child: Container(
        height: s.xl6 + s.md,
        padding: EdgeInsets.fromLTRB(s.xl2, 0, s.lg, 0),
        child: Row(
          spacing: s.xxs,
          children: [
            const DetailBackButton(),
            const DetailStepButtons(),
            Tooltip(
              message: l.copyId,
              child: InkWell(
                mouseCursor: WidgetStateMouseCursor.clickable,
                borderRadius: BorderRadius.circular(context.radii.md),
                onTap: () async {
                  await Clipboard.setData(
                    ClipboardData(text: '#${ticket.externalKey}'),
                  );
                  if (context.mounted) showAppSnack(context, l.idCopied);
                },
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: s.sm,
                    vertical: s.xs,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: s.sm,
                    children: [
                      ZenTaoKindIcon(ticket.externalType),
                      Text(
                        '#${ticket.externalKey}',
                        style: context.typography.bodyStrong.copyWith(
                          color: c.textPrimary,
                          fontWeight: FontWeight.w600,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const Spacer(),
            if (edit != null)
              AppIconButton(
                icon: LucideIcons.pencil300,
                tooltip: l.edit,
                // The editor takes the screen; the ticket returns when it closes.
                onPressed: () =>
                    ref.read(appNavProvider.notifier).openEditor(edit),
              ),
            if (url.isNotEmpty)
              AppIconButton(
                icon: LucideIcons.globe300,
                tooltip: l.openInBrowser,
                onPressed: () => openLinkExternally(url, inApp: false),
              ),
            ZenTaoDetailMenuButton(ticket: ticket),
            const DetailLayoutToggleButton(),
            const DetailPinButton(outlined: false),
            AppIconButton(
              icon: LucideIcons.x300,
              tooltip: l.close,
              onPressed: onClose,
            ),
          ],
        ),
      ),
    );
  }
}

/// The editor for a ZenTao bug or task; null for anything else.
TicketEditorRoute? _editRoute(Ticket ticket) =>
    switch (ticket.externalType?.toLowerCase()) {
      'bug' => EditBugRoute(
        accountId: ticket.accountId,
        bugId: ticket.externalKey,
        ticketId: ticket.id,
      ),
      'task' => EditTaskRoute(
        accountId: ticket.accountId,
        taskId: ticket.externalKey,
        ticketId: ticket.id,
      ),
      _ => null,
    };
