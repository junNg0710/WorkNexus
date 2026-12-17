import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The board columns the user folded or opened again, by column id
/// (`bug:closed`): true folded, false open. Every column starts open.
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
