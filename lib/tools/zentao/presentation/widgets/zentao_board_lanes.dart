import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/board/presentation/widgets/board_horizontal_scroll.dart';
import '../providers/zentao_board_fold_provider.dart';

/// Draws the column [id] at [width], or folded to a strip; [onFold] flips it.
typedef ZenTaoLaneBuilder =
    Widget Function(
      BuildContext context,
      String id, {
      required double width,
      required bool folded,
      required VoidCallback onFold,
    });

/// A ZenTao board's columns side by side, each its own width (a folded one a
/// strip), scrolling sideways when they don't fit. Every column starts open,
/// whatever it holds; one the user folds stays folded.
class ZenTaoBoardLanes extends ConsumerWidget {
  const ZenTaoBoardLanes({super.key, required this.lanes, required this.lane});

  /// The columns' ids, unique on the page and kept across visits:
  /// `bug:closed`.
  final List<String> lanes;
  final ZenTaoLaneBuilder lane;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.spacing;
    final z = context.sizes;
    final folds = ref.watch(zentaoBoardFoldProvider);
    return BoardHorizontalScroll(
      padding: EdgeInsets.fromLTRB(s.xl, 0, s.xl, s.xl),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: s.md,
        children: [
          for (final id in lanes)
            KeyedSubtree(
              key: ValueKey(id),
              child: lane(
                context,
                id,
                width: z.boardColumn,
                folded: folds[id] ?? false,
                onFold: () => ref
                    .read(zentaoBoardFoldProvider.notifier)
                    .flip(id, folded: folds[id] ?? false),
              ),
            ),
        ],
      ),
    );
  }
}
