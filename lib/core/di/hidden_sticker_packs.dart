import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Bundled sticker sets left out of the sticker panel and its suggestions.
/// The app wires it in from the feature that owns a set, so chat does not
/// import it. Empty when nothing is wired in (tests).
final hiddenStickerPacksProvider = Provider<Set<String>>((ref) => const {});
