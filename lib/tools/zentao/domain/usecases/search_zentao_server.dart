import '../../../../core/error/failure.dart';
import '../../../../core/error/result.dart';
import '../../../../core/util/fold_text.dart';
import '../entities/zentao_search_hit.dart';
import '../entities/zentao_server_match.dart';
import '../repositories/zentao_server_search.dart';
import '../value_objects/zentao_search_results.dart';

/// What ZenTao's own search found for [query], as kept on this device, and
/// the first [failure] when an account could not be searched or something
/// found could not be fetched (the rest still count).
typedef ZenTaoServerFind = ({
  String query,
  List<ZenTaoSearchHit> hits,
  Failure? failure,
});

/// Spotlight's fallback for what is not on this device yet: each account's
/// server searches for the query, and what it finds is fetched into the
/// local store, so it shows (and opens) like anything synced.
class SearchZenTaoServer {
  const SearchZenTaoServer(this._server, {this.limit = 5, this.minLength = 3});

  final ZenTaoServerSearch _server;

  /// How many show under All; the server's tab shows all it found.
  final int limit;

  /// Shorter queries match nearly everything (and what is found is stored),
  /// so they search nothing.
  final int minLength;

  static const _fold = FoldText();

  /// Whether [query] is long enough to search the servers.
  bool searches(String query) => _fold(query).length >= minLength;

  /// [stale] says when a newer query has replaced this one: then what was
  /// found is not fetched, so typing stores nothing for the words on the way.
  Future<ZenTaoServerFind> call(
    List<String> accountIds,
    String query, {
    bool Function()? stale,
  }) async {
    final q = query.trim();
    if (!searches(q)) {
      return (query: q, hits: const <ZenTaoSearchHit>[], failure: null);
    }
    Failure? failure;
    final matches = <ZenTaoServerMatch>[];
    for (final found in await Future.wait([
      for (final id in accountIds) _server.find(id, q),
    ])) {
      switch (found) {
        case Ok(:final value):
          matches.addAll(value);
        case Err(failure: final f):
          failure ??= f;
      }
    }
    if (stale?.call() ?? false) {
      return (query: q, hits: const <ZenTaoSearchHit>[], failure: failure);
    }
    final hits = <ZenTaoSearchHit>[];
    for (final loaded in await Future.wait([
      for (final m in matches) _server.load(m),
    ])) {
      switch (loaded) {
        case Ok(:final value):
          hits.add(value);
        case Err(failure: final f):
          failure ??= f;
      }
    }
    return (query: q, hits: hits, failure: failure);
  }

  /// What a tab shows of [hits]: none of what the [local] search already
  /// shows; all of them on the server's tab ([onTab]), the best [limit] on
  /// All.
  List<ZenTaoSearchHit> shown(
    List<ZenTaoSearchHit> hits,
    ZenTaoSearchResults local, {
    required bool onTab,
  }) {
    final known = {
      for (final group in local.groups.values)
        for (final hit in group) ?_key(hit),
    };
    final fresh = [
      for (final hit in hits)
        if (!known.contains(_key(hit))) hit,
    ];
    return onTab ? fresh : fresh.take(limit).toList();
  }

  static String? _key(ZenTaoSearchHit hit) => switch (hit) {
    ZenTaoTicketHit(:final ticket) => 'ticket:${ticket.id}',
    ZenTaoDocHit(:final accountId, :final doc) => 'doc:$accountId:${doc.id}',
    _ => null,
  };
}
