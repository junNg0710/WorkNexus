import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/di/service_locator.dart';
import '../../../../core/error/result.dart';
import '../../domain/repositories/chat_media_stickers_preference.dart';

final chatMediaStickersPreferenceProvider =
    Provider<ChatMediaStickersPreference>(
      (ref) => getIt<ChatMediaStickersPreference>(),
    );

/// Whether "Files & media" lists the stickers sent in a chat with its photos
/// and videos (off by default). Kept for the app's lifetime and on this
/// device.
class ChatMediaStickersVisibility extends AsyncNotifier<bool> {
  @override
  Future<bool> build() async =>
      // Unreadable, stickers stay out as they do by default.
      (await ref.read(chatMediaStickersPreferenceProvider).isShown())
          .valueOrNull ??
      false;

  /// Shows or hides them at once, then saves the choice. A failed save keeps
  /// the choice for this run and is returned for the caller to report.
  Future<Result<void>> setShown(bool shown) {
    state = AsyncData(shown);
    return ref.read(chatMediaStickersPreferenceProvider).setShown(shown);
  }
}

final chatMediaShowsStickersProvider =
    AsyncNotifierProvider<ChatMediaStickersVisibility, bool>(
      ChatMediaStickersVisibility.new,
      // A choice that cannot be read now won't be on a second try.
      retry: (_, _) => null,
    );
