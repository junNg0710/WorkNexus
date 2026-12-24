import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/domain/value_objects/zentao_bug_column.dart';
import '../../../../core/domain/value_objects/zentao_task_column.dart';
import '../../../../core/navigation/person_chip.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/chat_colors.dart';
import '../../../../core/widgets/hover_surface.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/usecases/build_zentao_list_bands.dart';
import '../util/zentao_list_format.dart';
import '../widgets/zentao_bug_column_parts.dart';
import '../widgets/zentao_task_column_parts.dart';

/// Keeps a band's heading at the top of the list while its rows scroll
/// under it, until the next band's heading pushes it away.
class ZenTaoListBandPin extends SliverPersistentHeaderDelegate {
  const ZenTaoListBandPin({
    required this.extent,
    required this.band,
    required this.folded,
    required this.onFold,
  });

  final double extent;
  final ZenTaoListBand<Enum> band;
  final bool folded;
  final VoidCallback onFold;

  @override
  double get minExtent => extent;

  @override
  double get maxExtent => extent;

  @override
  Widget build(BuildContext context, double shrink, bool overlaps) =>
      ZenTaoListBandHeader(band: band, folded: folded, onFold: onFold);

  @override
  bool shouldRebuild(ZenTaoListBandPin old) =>
      old.extent != extent ||
      old.band != band ||
      old.folded != folded ||
      old.onFold != onFold;
}

/// A band's heading: a caret that folds it, its status (dot and name) or
/// person, how many rows it holds ("12+" while more can load) and, on the
/// task page, the hours left on them.
class ZenTaoListBandHeader extends ConsumerWidget {
  const ZenTaoListBandHeader({
    super.key,
    required this.band,
    required this.folded,
    required this.onFold,
  });

  final ZenTaoListBand<Enum> band;
  final bool folded;
  final VoidCallback onFold;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final s = context.spacing;
    final z = context.sizes;
    final l = AppL10n.of(context);
    final t = context.typography;
    final soft = t.bodySm.copyWith(
      color: c.textSecondary,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final (String? name, Color? dot) = switch (band.column) {
      final ZenTaoBugColumn col => bugColumnVisual(context, col),
      final ZenTaoTaskColumn col => taskColumnVisual(context, col),
      _ => (null, null),
    };
    final nameStyle = t.listBand.copyWith(color: c.textPrimary);
    final person = band.person;
    final nameOf = ref.watch(personNameBuilderProvider);
    final Widget label = switch ((name, person, nameOf)) {
      (final name?, _, _) => Text(name, style: nameStyle),
      (null, final who?, final nameOf?) when band.tickets.isNotEmpty => nameOf(
        context,
        accountId: band.tickets.first.accountId,
        name: who,
        style: nameStyle,
      ),
      (null, final who?, _) => Text(who, style: nameStyle),
      (null, null, _) => Text(l.ticketUnassigned, style: nameStyle),
    };
    final count = band.tickets.length;
    final hours = band.hoursLeft;
    return ColoredBox(
      color: context.chatColors.canvas,
      child: Padding(
        padding: EdgeInsets.only(top: z.listBand - z.paneRow),
        child: HoverSurface(
          onTap: onFold,
          selected: !folded,
          height: z.paneRow,
          padding: EdgeInsets.symmetric(horizontal: s.lg),
          color: c.surface,
          borderRadius: BorderRadius.circular(context.radii.md),
          child: Row(
            spacing: s.md,
            children: [
              AnimatedRotation(
                turns: folded ? 0 : 0.25,
                duration: AppMotion.fast,
                child: Icon(
                  LucideIcons.chevronRight300,
                  size: z.iconSm,
                  color: c.textSecondary,
                ),
              ),
              if (dot != null)
                Container(
                  width: z.boardColumnDot,
                  height: z.boardColumnDot,
                  decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
                ),
              Expanded(
                child: Row(
                  spacing: s.md,
                  children: [
                    Flexible(child: label),
                    if (count > 0 || !band.more)
                      Text('$count${band.more ? '+' : ''}', style: soft),
                  ],
                ),
              ),
              if (hours > 0)
                Text(
                  l.taskHoursLeft(
                    '${zenTaoListHours(hours)}${band.more ? '+' : ''}',
                  ),
                  style: soft,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
