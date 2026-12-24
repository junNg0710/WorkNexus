import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/di/providers.dart';
import '../../../core/settings/app_settings.dart';
import '../../../core/theme/app_borders.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/tools/tool_registry_provider.dart';
import '../../../core/widgets/app_icon_button.dart';
import '../../../l10n/app_localizations.dart';
import 'detail_providers.dart';
import 'widgets/detail_header.dart';
import 'widgets/detail_refresh_bar.dart';
import 'widgets/detail_tab_bar.dart';
import 'widgets/detail_tab_body.dart';
import 'widgets/translation_footer.dart';

class DetailPanel extends ConsumerWidget {
  const DetailPanel({super.key, required this.ticketId, this.onClose});
  final String ticketId;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final ticket = ref.watch(ticketByIdProvider(ticketId));
    if (ticket == null) return _MissingTicket(onClose: onClose);
    final lookups = ref.watch(lookupsProvider);
    final account = lookups.accounts[ticket.accountId];
    final ws = account == null ? null : lookups.workspaces[account.workspaceId];
    final wsColor = ws == null ? c.workspaceFallback : Color(ws.colorValue);
    final tab = ref.watch(detailTabProvider(ticketId));
    final layout = ref.watch(appSettingsProvider.select((s) => s.detailLayout));
    // Pull fresh detail + comments from the provider when the panel opens.
    final detailLoading = ref
        .watch(ticketDetailSyncProvider(ticketId))
        .isLoading;
    final module = ref.watch(toolRegistryProvider)[ticket.providerType];
    final customDetail = module?.buildDetail(context, ticket, onClose: onClose);

    final Widget body;
    if (customDetail != null) {
      body = customDetail;
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DetailHeader(
            ticket: ticket,
            wsColor: wsColor,
            onClose: onClose ?? () {},
          ),
          DetailTabBar(ticketId: ticketId, current: tab),
          Expanded(
            child: DetailRefreshBar(
              refreshing: detailLoading,
              child: DetailTabBody(ticket: ticket, tab: tab, layout: layout),
            ),
          ),
          if (tab == DetailTab.translation)
            TranslationFooter(ticketId: ticketId),
        ],
      );
    }

    return Material(
      // Brightest surface so the slide-over reads as an elevated panel that
      // pops against the dimmed board behind it (white in light mode).
      color: c.card,
      // A clear edge, so the panel stands apart from the dimmed page: drawn
      // over the content, whose own fill would otherwise hide it.
      child: DecoratedBox(
        key: const ValueKey('detail-panel-edge'),
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          border: Border(left: BorderSide(color: c.borderStrong)),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: wsColor, width: context.borders.accent),
            ),
          ),
          child: body,
        ),
      ),
    );
  }
}

/// The panel while its ticket is not in the database (just fetched, or gone
/// after a sync): empty, but closable — pinned, there is no scrim to click.
class _MissingTicket extends StatelessWidget {
  const _MissingTicket({required this.onClose});

  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.colors.card,
      child: Align(
        alignment: AlignmentDirectional.topEnd,
        child: Padding(
          padding: EdgeInsets.all(context.spacing.xl),
          child: AppIconButton(
            outlined: true,
            icon: LucideIcons.x300,
            tooltip: AppL10n.of(context).close,
            onPressed: onClose,
          ),
        ),
      ),
    );
  }
}
