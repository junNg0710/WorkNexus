import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/widgets/app_context_menu.dart';
import '../../../../l10n/app_localizations.dart';
import 'zentao_action_items.dart';
import 'zentao_delete_ticket.dart';

/// What a ZenTao bug or task adds to the standard detail's "⋯" menu: what is
/// used now and then (cancelling a task, a copy, a subtask, a bug from it),
/// and deleting the ticket, set apart at the bottom. A story adds nothing.
List<AppMenuAction> zenTaoDetailMenu(
  BuildContext context,
  WidgetRef ref,
  Ticket ticket,
) {
  final kind = (ticket.externalType ?? '').toLowerCase();
  if (kind != 'bug' && kind != 'task') return const [];
  return [
    for (final item in listZenTaoActionItems(context, ref, ticket).more)
      (
        entry: AppMenuEntry(icon: item.look.icon, label: item.look.label),
        run: item.run,
      ),
    (
      entry: AppMenuEntry(
        icon: LucideIcons.trash2300,
        label: AppL10n.of(context).zentaoDelete,
        destructive: true,
        dividerBefore: true,
      ),
      run: () => deleteZenTaoTicket(context, ref, ticket),
    ),
  ];
}
