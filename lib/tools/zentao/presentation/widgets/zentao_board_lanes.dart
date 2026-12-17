import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/board/domain/entities/paged_view_state.dart';
import '../../../../shared/board/presentation/widgets/board_horizontal_scroll.dart';
import '../../domain/usecases/first_look_of_quiet_column.dart';
import '../providers/zentao_board_fold_provider.dart';

/// One column of a ZenTao board, as the board lays it out.
typedef ZenTaoLane = ({
  /// Unique on the page and kept across visits: `bug:closed`.
  String id,

  /// How many tickets it holds now.
  int count,

  /// The view that fills it, as far as it has loaded.
  PagedViewState view,

  /// Whether it is rarely worked on (see [FirstLookOfQuietColumn]).
  bool foldedAtFirst,
});

/// The board a set of lanes is on ([scope], its product or execution), and
/// whether it is ready for its columns' first looks to be kept: on screen,
/// its product or execution picked, its tickets read from the database.
typedef ZenTaoBoardLook = ({String? scope, bool ready});

/// Draws [lane] at [width], or folded to a strip; [onFold] flips it.
typedef ZenTaoLaneBuilder =
    Widget Function(
      BuildContext context,
      ZenTaoLane lane, {
      required double width,
      required bool folded,
      required VoidCallback onFold,
    });

/// A ZenTao board's columns side by side, each its own width (a folded one a
/// strip), scrolling sideways when they don't fit. A column rarely worked on
/// starts as [FirstLookOfQuietColumn] says, and keeps that look on its board
/// once it is settled; the user can fold or open any.
class ZenTaoBoardLanes extends ConsumerWidget {
  const ZenTaoBoardLanes({
    super.key,
    required this.lanes,
    required this.lane,
    required this.look,
    required this.shown,
  });

  final List<ZenTaoLane> lanes;
  final ZenTaoLaneBuilder lane;
  final ZenTaoBoardLook look;

  /// The ids of the tickets on the board, loaded or not.
  final Set<String> shown;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.spacing;
    final z = context.sizes;
    final toggled = ref.watch(zentaoBoardFoldProvider);
    final kept = ref.watch(zentaoBoardFirstFoldProvider);
    String key(ZenTaoLane l) => '${look.scope}|${l.id}';
    final now = {
      for (final l in lanes)
        if (l.foldedAtFirst && !kept.containsKey(key(l)))
          key(l): const FirstLookOfQuietColumn()(
            count: l.count,
            view: l.view,
            shown: shown,
          ),
    };
    final settled = {
      for (final MapEntry(:key, :value) in now.entries)
        if (value.settled) key: value.folded,
    };
    if (look.ready && settled.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) {
          ref.read(zentaoBoardFirstFoldProvider.notifier).remember(settled);
        }
      });
    }
    bool folded(ZenTaoLane l) =>
        toggled[l.id] ??
        (l.foldedAtFirst && (kept[key(l)] ?? now[key(l)]?.folded ?? false));
    final shut = [for (final l in lanes) folded(l)];
    return BoardHorizontalScroll(
      padding: EdgeInsets.fromLTRB(s.xl, 0, s.xl, s.xl),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: s.md,
        children: [
          for (final (i, l) in lanes.indexed)
            KeyedSubtree(
              key: ValueKey(l.id),
              child: lane(
                context,
                l,
                width: z.boardColumn,
                folded: shut[i],
                onFold: () => ref
                    .read(zentaoBoardFoldProvider.notifier)
                    .flip(l.id, folded: shut[i]),
              ),
            ),
        ],
      ),
    );
  }
}
