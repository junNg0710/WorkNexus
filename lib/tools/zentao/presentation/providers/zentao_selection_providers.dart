import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'zentao_board_providers.dart';

/// The ids of the rows ticked in the ZenTao bug list (`bugs: true`) or task
/// list, for a bulk action. Starts over when the list's product or execution
/// changes; ids no longer on screen are kept but never acted on (the list
/// intersects them with its rows).
class ZenTaoSelectionController extends Notifier<Set<String>> {
  ZenTaoSelectionController(this.bugs);

  final bool bugs;

  @override
  Set<String> build() {
    if (bugs) {
      ref.watch(selectedZenTaoProductProvider);
    } else {
      ref.watch(selectedZenTaoExecutionProvider);
    }
    return const <String>{};
  }

  void toggle(String id) =>
      state = state.contains(id) ? ({...state}..remove(id)) : {...state, id};

  /// Ticks [ids] when not all of them are, else unticks them.
  void toggleAll(Iterable<String> ids) {
    final all = ids.toSet();
    state = state.containsAll(all) ? state.difference(all) : {...state, ...all};
  }

  void set(Iterable<String> ids) => state = ids.toSet();

  void clear() => state = const <String>{};
}

final zentaoSelectionProvider = NotifierProvider.autoDispose
    .family<ZenTaoSelectionController, Set<String>, bool>(
      ZenTaoSelectionController.new,
    );
