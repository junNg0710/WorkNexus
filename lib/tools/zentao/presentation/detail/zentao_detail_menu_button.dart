import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_context_menu.dart';
import '../../../../core/widgets/app_icon_button.dart';
import '../../../../core/widgets/app_snack.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/detail/presentation/detail_providers.dart';
import '../../../../shared/detail/presentation/widgets/detail_header_title.dart';
import 'zentao_action_items.dart';
import 'zentao_delete_ticket.dart';

/// The "⋯" of a ZenTao ticket's page: refresh and copy; what is used now and
/// then (cancelling a task, a copy, a subtask, a bug from it); then Delete
/// set apart.
class ZenTaoDetailMenuButton extends ConsumerWidget {
  const ZenTaoDetailMenuButton({super.key, required this.ticket});

  final Ticket ticket;

  @override
  Widget build(BuildContext context, WidgetRef ref) => AppIconButton(
    icon: LucideIcons.ellipsis300,
    tooltip: AppL10n.of(context).more,
    onPressed: () => _show(context, ref),
  );

  Future<void> _show(BuildContext context, WidgetRef ref) async {
    final l = AppL10n.of(context);
    final url = ticket.url ?? '';
    final more = listZenTaoActionItems(context, ref, ticket).more;
    final box = context.findRenderObject() as RenderBox?;
    final at =
        box?.localToGlobal(Offset(0, box.size.height + context.spacing.xs)) ??
        Offset.zero;
    Future<void> copy(String text, String done) async {
      await Clipboard.setData(ClipboardData(text: text));
      if (context.mounted) showAppSnack(context, done);
    }

    final entries = <(AppMenuEntry, VoidCallback)>[
      (
        AppMenuEntry(icon: LucideIcons.refreshCw300, label: l.refresh),
        () => ref.invalidate(ticketDetailSyncProvider(ticket.id)),
      ),
      (
        AppMenuEntry(icon: LucideIcons.copy300, label: l.copyTitle),
        () => copy(ticketTitleWithRef(ticket), l.titleCopied),
      ),
      if (url.isNotEmpty)
        (
          AppMenuEntry(icon: LucideIcons.link300, label: l.copyLink),
          () => copy(url, l.linkCopied),
        ),
      for (final (i, item) in more.indexed)
        (
          AppMenuEntry(
            icon: item.look.icon,
            label: item.look.label,
            dividerBefore: i == 0,
          ),
          item.run,
        ),
      (
        AppMenuEntry(
          icon: LucideIcons.trash2300,
          label: l.zentaoDelete,
          destructive: true,
          dividerBefore: true,
        ),
        () => deleteZenTaoTicket(context, ref, ticket),
      ),
    ];
    final picked = await showAppContextMenu(
      context,
      at: at,
      entries: [for (final (entry, _) in entries) entry],
    );
    if (picked == null || !context.mounted) return;
    entries[picked].$2();
  }
}
