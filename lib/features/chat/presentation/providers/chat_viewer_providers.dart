import 'package:flutter_riverpod/legacy.dart';

/// Whether the image and video viewers fill the window rather than opening as
/// a smaller window over the app: one choice for both. Kept while the app
/// runs, so the next photo or video opens the same way; they open smaller
/// again after a restart.
final chatViewerFullWindowProvider = StateProvider<bool>((ref) => false);
