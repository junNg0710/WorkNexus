import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/tools/tool_registry_provider.dart';
import '../../../../core/widgets/app_context_menu.dart';
import '../../../../core/widgets/app_icon_button.dart';
import '../../../../core/widgets/app_snack.dart';
import '../../../../l10n/app_localizations.dart';
import '../detail_providers.dart';
import 'detail_header_title.dart';

/// The header's one "⋯" menu: refresh, copy title and copy link for every
/// ticket, then its own [actions] (an MR's) or the ones its tool adds (a ZenTao
/// bug's). Kept out of the header row so the title has less to compete with.
class DetailHeaderMoreButton extends ConsumerWidget {
  const DetailHeaderMoreButton({
    super.key,
    required this.ticket,
    this.actions = const [],
  });

  final Ticket ticket;
  final List<AppMenuAction> actions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppL10n.of(context);
    return AppIconButton(
      outlined: true,
      icon: LucideIcons.ellipsis300,
      tooltip: l.more,
      onPressed: () => _open(context, ref),
    );
  }

  Future<void> _open(BuildContext context, WidgetRef ref) async {
    final l = AppL10n.of(context);
    final url = ticket.url ?? '';
    final own = [
      ...actions,
      ...?ref
          .read(toolRegistryProvider)[ticket.providerType]
          ?.detailMenu(context, ref, ticket),
    ];
    final items = <AppMenuAction>[
      (
        entry: AppMenuEntry(icon: LucideIcons.refreshCw300, label: l.refresh),
        run: () => ref.invalidate(ticketDetailSyncProvider(ticket.id)),
      ),
      (
        entry: AppMenuEntry(icon: LucideIcons.copy300, label: l.copyTitle),
        run: () => _copy(context, ticketTitleWithRef(ticket), l.titleCopied),
      ),
      if (url.isNotEmpty)
        (
          entry: AppMenuEntry(icon: LucideIcons.link300, label: l.copyLink),
          run: () => _copy(context, url, l.linkCopied),
        ),
      for (final (i, (:entry, :run)) in own.indexed)
        (entry: i == 0 ? entry.withDivider() : entry, run: run),
    ];
    final box = context.findRenderObject() as RenderBox?;
    final at =
        box?.localToGlobal(Offset(0, box.size.height + context.spacing.xs)) ??
        Offset.zero;
    final picked = await showAppContextMenu(
      context,
      at: at,
      entries: [for (final item in items) item.entry],
    );
    if (picked == null || !context.mounted) return;
    items[picked].run();
  }

  Future<void> _copy(BuildContext context, String text, String done) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) showAppSnack(context, done);
  }
}
