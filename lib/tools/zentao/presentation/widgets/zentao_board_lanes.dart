import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/board/domain/entities/paged_view_state.dart';
import '../../../../shared/board/presentation/widgets/board_horizontal_scroll.dart';
import '../providers/zentao_board_fold_provider.dart';

/// One column of a ZenTao board, as the board lays it out.
typedef ZenTaoLane = ({
  /// Unique on the page and kept across visits: `bug:closed`.
  String id,

  /// The server view its tickets come from, to tell an empty one.
  PagedViewState stream,

  /// Whether it starts folded: what is rarely worked on.
  bool foldedAtFirst,
});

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
/// strip), scrolling sideways when they don't fit.
/// A column starts folded when it is one rarely worked on or has nothing in
/// it; the user can fold or open any.
class ZenTaoBoardLanes extends ConsumerWidget {
  const ZenTaoBoardLanes({super.key, required this.lanes, required this.lane});

  final List<ZenTaoLane> lanes;
  final ZenTaoLaneBuilder lane;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.spacing;
    final z = context.sizes;
    final toggled = ref.watch(zentaoBoardFoldProvider);
    bool folded(ZenTaoLane l) =>
        toggled[l.id] ??
        (l.foldedAtFirst ||
            (l.stream.started && !l.stream.hasMore && l.stream.total == 0));
    final shut = [for (final l in lanes) folded(l)];
    return BoardHorizontalScroll(
      padding: EdgeInsets.fromLTRB(s.xl, s.xxs, s.xl, s.xl),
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
