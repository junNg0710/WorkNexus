import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/di/providers.dart';
import '../../../../core/domain/entities/provider_entity.dart';
import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/domain/value_objects/unified_status.dart';
import '../../../../core/domain/value_objects/zentao_ticket_id.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/util/ticket_flow_labels.dart';
import '../../../../core/widgets/app_snack.dart';
import '../../../../core/widgets/hover_surface.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/value_objects/zentao_quiet_columns.dart';
import '../widgets/zentao_formatters.dart';

/// A list row's title: its number, its tags greyed, the title on one line,
/// and under it what places it — the parent of a subtask, how far a
/// parent's subtasks are, or why a bug was let go. On hover a button copies
/// the title.
class ZenTaoListTitle extends ConsumerWidget {
  const ZenTaoListTitle({
    super.key,
    required this.ticket,
    required this.hovered,
  });

  final Ticket ticket;
  final bool hovered;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l = AppL10n.of(context);
    final t = context.typography;
    final s = context.spacing;
    final (title, tags) = ZenTaoFormatters.extractTags(ticket.title);
    final entity = ticket.providerEntity;
    final parentId = switch (entity) {
      ZenTaoTaskEntity(:final parentId?) => parentId,
      _ => null,
    };
    final parentName = switch (entity) {
      ZenTaoTaskEntity(:final parentName?) => parentName,
      _ when parentId != null => ref.watch(
        ticketByIdProvider(
          zenTaoTicketId(ticket.accountId, 'task', parentId),
        ).select((p) => p?.title),
      ),
      _ => null,
    };
    final under = switch (entity) {
      _ when parentId != null => ['#$parentId', ?parentName].join(' '),
      ZenTaoTaskEntity(:final subtasks) when subtasks.isNotEmpty =>
        l.ticketSubtasksDone(
          subtasks.where((x) => x.status == UnifiedStatus.done).length,
          subtasks.length,
        ),
      ZenTaoBugEntity(:final resolution?)
          when !zenTaoPlainResolutions.contains(resolution) =>
        ticketResolutionLabel(l, resolution),
      _ => null,
    };
    final soft = t.bodySm.copyWith(color: c.textSecondary);
    return Stack(
      alignment: Alignment.centerRight,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(vertical: s.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: '#${ticket.externalKey}',
                      style: soft.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    WidgetSpan(child: SizedBox(width: s.md)),
                    if (tags.isNotEmpty)
                      TextSpan(
                        text: '${tags.map((x) => '[$x]').join()} ',
                        style: t.listTitle.copyWith(
                          color: c.textSecondary,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    TextSpan(text: title),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.listTitle.copyWith(color: c.textPrimary),
              ),
              if (under != null)
                Row(
                  spacing: s.xs,
                  children: [
                    if (parentId != null)
                      Icon(
                        LucideIcons.cornerUpLeft300,
                        size: context.sizes.iconXs,
                        color: c.textSecondary,
                      ),
                    Flexible(
                      child: Text(
                        under,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: soft,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
        Visibility.maintain(
          visible: hovered,
          child: _CopyTitle(ticket: ticket),
        ),
      ],
    );
  }
}

/// Copies the title, then shows a tick for a moment.
class _CopyTitle extends StatefulWidget {
  const _CopyTitle({required this.ticket});

  final Ticket ticket;

  @override
  State<_CopyTitle> createState() => _CopyTitleState();
}

class _CopyTitleState extends State<_CopyTitle> {
  Timer? _done;

  @override
  void dispose() {
    _done?.cancel();
    super.dispose();
  }

  Future<void> _copy() async {
    final l = AppL10n.of(context);
    await Clipboard.setData(ClipboardData(text: widget.ticket.title));
    if (!mounted) return;
    showAppSnack(context, l.titleCopied);
    _done?.cancel();
    setState(() {
      _done = Timer(const Duration(seconds: 2), () {
        if (mounted) setState(() => _done = null);
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l = AppL10n.of(context);
    final copied = _done != null;
    return Tooltip(
      message: copied ? l.titleCopied : l.copyTitle,
      child: HoverSurface(
        onTap: _copy,
        semanticLabel: l.copyTitle,
        width: context.sizes.controlSm,
        height: context.sizes.controlSm,
        alignment: Alignment.center,
        color: c.card,
        border: Border.all(color: c.border),
        borderRadius: BorderRadius.circular(context.radii.sm),
        child: Icon(
          copied ? LucideIcons.check300 : LucideIcons.copy300,
          size: context.sizes.iconSm,
          color: copied ? c.success : c.textSecondary,
        ),
      ),
    );
  }
}
