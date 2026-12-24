import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/value_objects/zentao_bug_stream.dart';
import 'zentao_board_providers.dart';

/// How many of [view]'s bugs the page shows. One view feeds several columns
/// (To close → Resolved, Postponed, Non-fix; Assigned to me → all of them):
/// what it has turned up is the bugs across all of them, which tells a
/// filtered page whether loading still turns up matches.
final zentaoBugViewVisibleProvider = Provider.autoDispose
    .family<int, ZenTaoBugStream>((ref, view) {
      final related = ref.watch(zentaoBugRelatedProvider);
      return ref.watch(
        zentaoBugBoardProvider.select(
          (board) => board.columns
              .where(
                (c) => ZenTaoBugStream.of(c.column, related: related) == view,
              )
              .fold(0, (sum, c) => sum + c.count),
        ),
      );
    });
