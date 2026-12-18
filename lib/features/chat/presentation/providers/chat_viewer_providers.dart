import 'package:flutter_riverpod/legacy.dart';

/// Whether the image viewer fills the window rather than opening as a smaller
/// window over the app. Kept while the app runs, so the next image opens the
/// same way; it opens smaller again after a restart.
final chatViewerFullWindowProvider = StateProvider<bool>((ref) => false);
