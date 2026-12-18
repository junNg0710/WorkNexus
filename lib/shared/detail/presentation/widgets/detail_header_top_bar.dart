import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/providers.dart';
import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/domain/value_objects/provider_type.dart';
import '../../../../core/navigation/navigation_providers.dart';
import '../../../../core/navigation/ticket_editor_route.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/semantic.dart';
import '../../../../core/widgets/badges.dart';
import '../../../../core/widgets/ticket_kind_icon.dart';
import '../../../../l10n/app_localizations.dart';
import 'detail_top_bar.dart';

/// The standard detail's first row (see [DetailTopBar]): a ticket placed by its
/// workspace and ref, edited in the app when it is a ZenTao bug or task.
class DetailHeaderTopBar extends ConsumerWidget {
  const DetailHeaderTopBar({
    super.key,
    required this.ticket,
    required this.wsColor,
    required this.onClose,
  });

  final Ticket ticket;
  final Color wsColor;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l = AppL10n.of(context);
    final lookups = ref.watch(lookupsProvider);
    final account = lookups.accounts[ticket.accountId];
    final ws = account == null ? null : lookups.workspaces[account.workspaceId];
    final quiet = context.typography.bodySm.copyWith(color: c.textTertiary);
    return DetailTopBar(
      ticket: ticket,
      onClose: onClose,
      onEdit: switch (_editRoute(ticket)) {
        // The editor takes the screen; the detail returns when it closes.
        final route? =>
          () => ref.read(appNavProvider.notifier).openEditor(route),
        null => null,
      },
      place: Row(
        children: [
          WorkspaceBadge(wsColor, ws?.shortCode ?? '?', iconKey: ws?.iconKey),
          SizedBox(width: context.spacing.sm),
          Flexible(
            child: Text(
              ws?.isPersonal == true ? l.personal : (ws?.name ?? ''),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: quiet.copyWith(color: c.textSecondary),
            ),
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: context.spacing.sm),
            child: Text('/', style: quiet),
          ),
          TicketKindIcon(ticket.externalType, size: context.sizes.iconSm),
          SizedBox(width: context.spacing.sm),
          Text(
            ticketRef(
              ticket.providerType,
              ticket.externalKey,
              ticket.externalType,
            ),
            style: context.typography.mono.copyWith(color: c.textTertiary),
          ),
        ],
      ),
    );
  }
}

/// The editor for a ZenTao bug or task; null for anything else.
TicketEditorRoute? _editRoute(Ticket ticket) {
  if (ticket.providerType != ProviderType.zentao) return null;
  return switch (ticket.externalType?.toLowerCase()) {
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
}
