import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/navigation/ticket_sequence.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_state_view.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/usecases/build_zentao_list_bands.dart';
import '../../domain/usecases/pick_zentao_list_columns.dart';
import '../../domain/value_objects/zentao_list_column.dart';
import '../../domain/value_objects/zentao_list_group.dart';
import '../../domain/value_objects/zentao_quiet_columns.dart';
import '../providers/zentao_list_provider.dart';
import '../providers/zentao_list_providers.dart';
import '../providers/zentao_selection_providers.dart';
import '../widgets/zentao_bulk_bar.dart';
import 'zentao_list_band_end.dart';
import 'zentao_list_band_header.dart';
import 'zentao_list_grid.dart';
import 'zentao_list_header.dart';
import 'zentao_list_row.dart';

/// Where a band's fold is kept: its status, its person, or the one band.
String _bandKey(ZenTaoListBand<Enum> band) => switch (band) {
  ZenTaoListBand(:final column?) => column.name,
  ZenTaoListBand(group: ZenTaoListGroup.assignee, :final person) =>
    'who:${person ?? ''}',
  _ => 'all',
};

/// A ZenTao page's List: its column heads, then its rows in bands (one per
/// status, per person, or one), each band's heading pinned while its rows
/// scroll. [room] is the page's width, which decides the columns shown.
class ZenTaoListView extends ConsumerWidget {
  const ZenTaoListView({super.key, required this.bugs, required this.room});

  /// The bug page, else the task page.
  final bool bugs;
  final double room;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final z = context.sizes;
    final s = context.spacing;
    final l = AppL10n.of(context);
    final model = ref.watch(zentaoListProvider(bugs));
    final group = ref.watch(zentaoListGroupProvider(bugs)).group;
    final columns = [
      for (final x in const PickZenTaoListColumns()(
        bugs: bugs,
        room: room,
        group: group,
        statusRoom: context.sizes.listStatus,
        overrides: ref.watch(zentaoListColumnsProvider(bugs)),
      ))
        if (x.shown) x.column,
    ];
    final folds = ref.watch(zentaoListFoldProvider(bugs));
    // A quiet status starts folded while it holds rows (board columns all
    // start open); one with none yet starts open, which loads its view
    // (Bugs' Closed).
    bool folded(ZenTaoListBand<Enum> band) =>
        group != ZenTaoListGroup.none &&
        (folds[_bandKey(band)] ??
            (zenTaoQuietColumns.contains(band.column) &&
                band.tickets.isNotEmpty));
    final picking = ref.watch(
      zentaoSelectionProvider(bugs).select((ids) => ids.isNotEmpty),
    );
    if (model.bands.isEmpty && model.pending == null) {
      return AppStateView.empty(
        icon: LucideIcons.listFilter300,
        title: l.emptyTitle,
        message: l.emptyDesc,
      );
    }
    final open = [
      for (final band in model.bands)
        if (!folded(band)) ...band.tickets,
    ];
    final edge = EdgeInsets.symmetric(horizontal: s.xl3);
    final slivers = [
      for (final band in model.bands)
        SliverPadding(
          padding: edge,
          sliver: _Band(
            band: band,
            bugs: bugs,
            columns: columns,
            titled: group != ZenTaoListGroup.none,
            folded: folded(band),
            onFold: () => ref
                .read(zentaoListFoldProvider(bugs).notifier)
                .flip(_bandKey(band), folded: folded(band)),
          ),
        ),
      // Not grouped by status, the rows cannot say which view they came
      // from: the next view with pages left loads at the end.
      if (model.pending case final pending?
          when group != ZenTaoListGroup.status)
        SliverToBoxAdapter(
          child: ZenTaoListBandEnd(key: ValueKey(pending), column: pending),
        ),
      // Room under the last row for the bar of a bulk action.
      SliverToBoxAdapter(
        child: SizedBox(height: picking ? s.xl6 + s.xl5 : s.xl3),
      ),
    ];
    return ZenTaoBoardBulkLayer(
      tickets: model.tickets,
      bugs: bugs,
      child: LayoutBuilder(
        builder: (context, box) {
          final least = zenTaoListMinWidth(z, s, columns) + s.xl3 * 2;
          final width = math.max(box.maxWidth, least);
          final body = SizedBox(
            width: width,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: edge,
                  child: ZenTaoListHeader(
                    bugs: bugs,
                    columns: columns,
                    rows: open,
                  ),
                ),
                Expanded(
                  // Previous / Next on a row's page go through the rows shown.
                  child: TicketSequence(
                    ids: [for (final t in open) t.id],
                    child: CustomScrollView(slivers: slivers),
                  ),
                ),
              ],
            ),
          );
          // Too narrow for its columns, the list scrolls sideways.
          return width > box.maxWidth
              ? SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: body,
                )
              : body;
        },
      ),
    );
  }
}

/// One band: its pinned heading (none when the rows are not grouped), its
/// rows unless folded, and its end while its view has more pages.
class _Band extends StatelessWidget {
  const _Band({
    required this.band,
    required this.bugs,
    required this.columns,
    required this.titled,
    required this.folded,
    required this.onFold,
  });

  final ZenTaoListBand<Enum> band;
  final bool bugs;
  final List<ZenTaoListColumn> columns;
  final bool titled;
  final bool folded;
  final VoidCallback onFold;

  @override
  Widget build(BuildContext context) {
    final column = band.column;
    return SliverMainAxisGroup(
      slivers: [
        if (titled)
          SliverPersistentHeader(
            pinned: true,
            delegate: ZenTaoListBandPin(
              extent: context.sizes.listBand,
              band: band,
              folded: folded,
              onFold: onFold,
            ),
          ),
        if (!folded) ...[
          SliverList.builder(
            itemCount: band.tickets.length,
            itemBuilder: (context, i) => ZenTaoListRow(
              key: ValueKey(band.tickets[i].id),
              ticket: band.tickets[i],
              bugs: bugs,
              columns: columns,
            ),
          ),
          if (band.more && column != null)
            SliverToBoxAdapter(child: ZenTaoListBandEnd(column: column)),
        ],
      ],
    );
  }
}
