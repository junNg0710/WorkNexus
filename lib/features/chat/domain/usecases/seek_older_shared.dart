import '../../../../core/error/failure.dart';
import '../../../../core/error/result.dart';
import '../repositories/chat_repository.dart';
import '../value_objects/chat_media_kind.dart';
import 'is_sticker_attachment.dart';
import 'list_chat_links.dart';
import 'list_chat_work.dart';
import 'load_older_timeline_page.dart';

/// What the lists beside a chat can hold more of once older messages are
/// stored.
sealed class ChatShared {
  const ChatShared();
}

/// Linked tickets of one kind, or of any.
final class SharedWork extends ChatShared {
  const SharedWork([this.kind]);
  final ChatWorkKind? kind;
}

/// Photos and videos.
final class SharedMedia extends ChatShared {
  const SharedMedia();
}

/// Other files.
final class SharedFiles extends ChatShared {
  const SharedFiles();
}

/// Links, other than those to tickets.
final class SharedLinks extends ChatShared {
  const SharedLinks();
}

/// Stores older pages of a chat until one brings something wanted that is not
/// listed yet, so asking for more never looks like nothing happened in a
/// stretch of plain talk. Stops after [maxPages] pages all the same.
class SeekOlderShared {
  const SeekOlderShared(this._repository, {this.maxPages = 8});

  final ChatRepository _repository;
  final int maxPages;

  /// Whether the start of the chat was reached. [onPage] is told of each page
  /// stored and says whether to go on.
  Future<Result<bool>> call(
    String accountId,
    String chatGid,
    ChatShared wanted, {
    bool Function()? onPage,
  }) async {
    try {
      final before = await _count(accountId, chatGid, wanted);
      for (var page = 0; page < maxPages; page++) {
        final step = await LoadOlderTimelinePage(_repository)(
          accountId: accountId,
          chatGid: chatGid,
        );
        switch (step) {
          case Err(:final failure):
            return Err(failure);
          case Ok(value: (loaded: _, reachesStart: true)):
            return const Ok(true);
          case Ok():
            if (!(onPage?.call() ?? true)) return const Ok(false);
            if (await _count(accountId, chatGid, wanted) > before) {
              return const Ok(false);
            }
        }
      }
      return const Ok(false);
    } on Exception catch (e) {
      // The stored messages are read from a stream, which fails by throwing.
      return Err(StorageFailure('Reading the chat failed', cause: e));
    }
  }

  Future<int> _count(
    String accountId,
    String chatGid,
    ChatShared wanted,
  ) async {
    if (wanted is SharedWork || wanted is SharedLinks) {
      final messages = await _repository
          .watchLinkMessages(accountId, chatGid)
          .first;
      return switch (wanted) {
        SharedWork(:final kind) => const ListChatWork()(
          messages,
        ).where((link) => kind == null || link.kind == kind).length,
        _ => const ListChatLinks()(messages).length,
      };
    }
    const isSticker = IsStickerAttachment();
    final files = wanted is SharedFiles;
    final messages = await _repository
        .watchAttachments(accountId, chatGid)
        .first;
    return messages
        .where(
          (m) =>
              !isSticker(m.content) &&
              (chatMediaKindOf(m.content) == ChatMediaKind.file) == files,
        )
        .length;
  }
}
