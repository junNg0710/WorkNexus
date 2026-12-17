import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The board columns the user folded or opened against how they start,
/// by column id (`bug:closed`): true folded, false open.
// Kept for the session: the settings table would need a new column for it.
final zentaoBoardFoldProvider =
    NotifierProvider<ZenTaoBoardFoldController, Map<String, bool>>(
      ZenTaoBoardFoldController.new,
    );

class ZenTaoBoardFoldController extends Notifier<Map<String, bool>> {
  @override
  Map<String, bool> build() => const {};

  /// Folds an open column, opens a folded one.
  void flip(String column, {required bool folded}) =>
      state = {...state, column: !folded};
}

/// How each rarely worked on column first looked on each board, by
/// `scope|column` (`42|bug:closed`): true folded. A column starts folded
/// only while it holds tickets; remembering how it first looked keeps it
/// from folding the moment its view loads some.
// Kept for the session, like the folds themselves.
final zentaoBoardFirstFoldProvider =
    NotifierProvider<ZenTaoBoardFirstFoldController, Map<String, bool>>(
      ZenTaoBoardFirstFoldController.new,
    );

class ZenTaoBoardFirstFoldController extends Notifier<Map<String, bool>> {
  @override
  Map<String, bool> build() => const {};

  /// Keeps the first look of each of [looks] not seen before.
  void remember(Map<String, bool> looks) {
    final fresh = {
      for (final MapEntry(:key, :value) in looks.entries)
        if (!state.containsKey(key)) key: value,
    };
    if (fresh.isNotEmpty) state = {...state, ...fresh};
  }
}
