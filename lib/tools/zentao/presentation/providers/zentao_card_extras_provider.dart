import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What a ZenTao card can show besides what it always does, turned on from
/// the board's Display menu.
enum ZenTaoCardExtra {
  /// The name of who has it, beside the faces.
  assignee,

  /// A subtask's parent task.
  parent,

  /// The hours a task has left.
  hoursLeft,

  /// How long ago it last changed.
  updated,
}

/// The extras the cards show now. At first a subtask's parent and when each
/// last changed: on the task page both, on the bug page (no parents) the
/// time alone.
// Kept for the session: the settings table would need a new column for it.
final zentaoCardExtrasProvider =
    NotifierProvider<ZenTaoCardExtrasController, Set<ZenTaoCardExtra>>(
      ZenTaoCardExtrasController.new,
    );

class ZenTaoCardExtrasController extends Notifier<Set<ZenTaoCardExtra>> {
  @override
  Set<ZenTaoCardExtra> build() => const {
    ZenTaoCardExtra.parent,
    ZenTaoCardExtra.updated,
  };

  void flip(ZenTaoCardExtra extra) => state = state.contains(extra)
      ? ({...state}..remove(extra))
      : {...state, extra};
}
