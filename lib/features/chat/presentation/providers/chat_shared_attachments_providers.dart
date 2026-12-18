import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/chat_message.dart';
import '../../domain/entities/chat_sticker.dart';
import '../../domain/usecases/is_sticker_attachment.dart';
import 'chat_media_stickers_providers.dart';
import 'chat_providers.dart';
import 'sticker_providers.dart';

/// Tells the stickers sent in chats from shared photos, by file name. Needs
/// the library only for the bundled sets' names, which never change while
/// the app runs. Not retried: a library that fails to load won't load on a
/// second try, and the test does without those names.
final stickerAttachmentTestProvider =
    FutureProvider.autoDispose<IsStickerAttachment>((ref) async {
      final library = await ref.watch(stickerRepositoryProvider).stickers();
      return IsStickerAttachment.forLibrary(
        library.valueOrNull ?? const <ChatSticker>[],
      );
    }, retry: (_, _) => null);

/// A chat's image and file messages ([chatAttachmentsProvider]) without the
/// stickers sent in it, unless the user shows them
/// ([chatMediaShowsStickersProvider]): what "Files & media" and the media
/// viewers list.
final chatSharedAttachmentsProvider = Provider.autoDispose
    .family<AsyncValue<List<ChatMessage>>, ChatThreadKey>((ref, key) {
      // All watched up front, so they load together; the library also while
      // stickers show, so hiding them again is instant.
      final attachments = ref.watch(chatAttachmentsProvider(key));
      final test = ref.watch(stickerAttachmentTestProvider);
      final shows = ref.watch(chatMediaShowsStickersProvider);
      // Until the choice is known: a list that would jump once it is.
      if (!shows.hasValue && !shows.hasError) return const AsyncLoading();
      if (shows.value ?? false) return attachments;
      // A library that cannot be read leaves the names every sticker is sent
      // under to go by, rather than failing the list.
      final isSticker =
          test.value ?? (test.hasError ? const IsStickerAttachment() : null);
      // Waits for the library (read once, quickly) rather than showing its
      // stickers for a moment.
      if (isSticker == null) return const AsyncLoading();
      return attachments.whenData(
        (all) => [
          for (final m in all)
            if (!isSticker(m.content)) m,
        ],
      );
    });
