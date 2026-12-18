import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/providers.dart';
import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/navigation/navigation_providers.dart';
import '../../../../core/widgets/app_confirm_dialog.dart';
import '../../../../core/widgets/app_snack.dart';
import '../../../../l10n/app_localizations.dart';

/// Asks, then deletes ZenTao bug or task [ticket] and closes its detail
/// panel, since the ticket is gone from the local database too.
Future<void> deleteZenTaoTicket(
  BuildContext context,
  WidgetRef ref,
  Ticket ticket,
) async {
  final l = AppL10n.of(context);
  final confirmed = await AppConfirmDialog.show(
    context,
    title: l.zentaoDeleteTitle(ticket.externalKey),
    message: l.zentaoDeleteMessage(ticket.title),
    confirmLabel: l.zentaoDelete,
    destructive: true,
  );
  if (!confirmed || !context.mounted) return;
  final res = await ref
      .read(zenTaoWorkflowServiceProvider)
      .deleteTicket(ticket);
  if (!context.mounted) return;
  if (res.isOk) {
    ref.read(appNavProvider.notifier).closeTicket();
    showAppSnack(context, l.zentaoDeleted(ticket.externalKey));
  } else {
    showAppSnack(
      context,
      l.actionFailed(res.failureOrNull?.message ?? ''),
      isError: true,
    );
  }
}
