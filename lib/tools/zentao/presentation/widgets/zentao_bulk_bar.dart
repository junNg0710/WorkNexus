import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_popup_card.dart';
import '../../../../l10n/app_localizations.dart';
import '../detail/zentao_bulk_assign_dialog.dart';
import '../providers/zentao_selection_providers.dart';

/// What the list offers for the rows ticked in it ([selected], all on
/// screen): how many there are, assigning them at once, and clearing them.
class ZenTaoBulkBar extends ConsumerWidget {
  const ZenTaoBulkBar({super.key, required this.selected, required this.bugs});

  final List<Ticket> selected;
  final bool bugs;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppL10n.of(context);
    final s = context.spacing;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          l.zentaoBulkSelected(selected.length),
          style: context.typography.caption.copyWith(
            color: context.colors.accent,
            fontWeight: FontWeight.w600,
          ),
        ),
        SizedBox(width: s.md),
        AppButton.outlined(
          size: AppButtonSize.xxSmall,
          icon: LucideIcons.userPlus300,
          onPressed: () => showDialog<void>(
            context: context,
            builder: (_) =>
                ZenTaoBulkAssignDialog(tickets: selected, bugs: bugs),
          ),
          child: Text(l.assign),
        ),
        SizedBox(width: s.xs),
        AppButton.textNeutral(
          size: AppButtonSize.xxSmall,
          onPressed: () =>
              ref.read(zentaoSelectionProvider(bugs).notifier).clear(),
          child: Text(l.zentaoClearSelection),
        ),
      ],
    );
  }
}

/// The list's caption: [idle] (its count) until a row on screen ([rows]) is
/// ticked, then the [ZenTaoBulkBar] for the ticked ones.
class ZenTaoBulkCaption extends ConsumerWidget {
  const ZenTaoBulkCaption({
    super.key,
    required this.rows,
    required this.bugs,
    required this.idle,
  });

  final List<Ticket> rows;
  final bool bugs;
  final Widget idle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ticked = ref.watch(zentaoSelectionProvider(bugs));
    final picked = [
      for (final t in rows)
        if (ticked.contains(t.id)) t,
    ];
    if (picked.isEmpty) return idle;
    return ZenTaoBulkBar(selected: picked, bugs: bugs);
  }
}

/// A board with the [ZenTaoBulkBar] floating at its foot while a card on it
/// ([tickets], every card the board holds) is ticked.
class ZenTaoBoardBulkLayer extends ConsumerWidget {
  const ZenTaoBoardBulkLayer({
    super.key,
    required this.tickets,
    required this.bugs,
    required this.child,
  });

  final List<Ticket> tickets;
  final bool bugs;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ticked = ref.watch(zentaoSelectionProvider(bugs));
    final picked = [
      for (final t in tickets)
        if (ticked.contains(t.id)) t,
    ];
    final s = context.spacing;
    return Stack(
      fit: StackFit.expand,
      children: [
        child,
        if (picked.isNotEmpty)
          Positioned(
            left: 0,
            right: 0,
            bottom: s.xl5,
            child: Center(
              child: AppPopupCard(
                padding: EdgeInsets.symmetric(horizontal: s.lg, vertical: s.sm),
                child: ZenTaoBulkBar(selected: picked, bugs: bugs),
              ),
            ),
          ),
      ],
    );
  }
}
