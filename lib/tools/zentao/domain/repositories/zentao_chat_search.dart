import '../../../../core/error/result.dart';
import '../entities/zentao_chat_hit.dart';
import '../entities/zentao_person.dart';

/// ZenTao chat messages and the people chat knows, stored on this device, for
/// Spotlight. The chat feature owns them: the composition root adapts it to
/// this port, so the tool never imports chat.
abstract interface class ZenTaoChatSearch {
  /// Stored text messages of [accountId] that contain [query] (case and
  /// Vietnamese diacritics ignored), newest first, at most [limit].
  Future<Result<List<ZenTaoChatHit>>> search(
    String accountId,
    String query, {
    required int limit,
  });

  /// The users of [accountId] that chat knows (deleted ones left out).
  Future<Result<List<ZenTaoPerson>>> people(String accountId);
}
