import '../../../../core/error/failure.dart';
import '../../../../core/error/result.dart';
import '../../../../core/util/fold_text.dart';
import '../entities/zentao_chat_hit.dart';
import '../repositories/zentao_chat_search.dart';

/// What a message search across accounts found, newest first, and the first
/// [failure] when an account could not be searched (the other accounts'
/// messages still count).
typedef ZenTaoMessageSearch = ({List<ZenTaoChatHit> hits, Failure? failure});

/// Spotlight's chat messages: the stored messages of every account that
/// contain the query, merged newest first. One search brings enough for the
/// Messages tab ([tabLimit]); the All tab shows the newest [limit] of them
/// (see [shown]), so switching tabs searches nothing again.
class SearchZenTaoMessages {
  const SearchZenTaoMessages(
    this._chats, {
    this.limit = 5,
    this.tabLimit = 30,
    this.minLength = 2,
  });

  final ZenTaoChatSearch _chats;
  final int limit;
  final int tabLimit;

  /// Shorter queries match nearly every message, so they search none.
  final int minLength;

  static const _fold = FoldText();

  /// Whether [query] is long enough to search messages.
  bool searches(String query) => _fold(query).length >= minLength;

  Future<ZenTaoMessageSearch> call(
    List<String> accountIds,
    String query,
  ) async {
    final q = query.trim();
    if (!searches(q)) return (hits: const <ZenTaoChatHit>[], failure: null);
    final hits = <ZenTaoChatHit>[];
    Failure? failure;
    for (final id in accountIds) {
      switch (await _chats.search(id, q, limit: tabLimit)) {
        case Ok(:final value):
          hits.addAll(value);
        case Err(failure: final f):
          failure ??= f;
      }
    }
    hits.sort((a, b) => b.sentAt.compareTo(a.sentAt));
    return (hits: hits.take(tabLimit).toList(), failure: failure);
  }

  /// What a tab shows of [hits]: all of them on the Messages tab ([onTab]),
  /// the newest [limit] on All.
  List<ZenTaoChatHit> shown(List<ZenTaoChatHit> hits, {required bool onTab}) =>
      onTab ? hits : hits.take(limit).toList();
}
