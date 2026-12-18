import '../../../../core/util/fold_text.dart';
import '../entities/zentao_search_hit.dart';
import '../value_objects/zentao_search_index.dart';
import '../value_objects/zentao_search_kind.dart';
import '../value_objects/zentao_search_results.dart';

/// Spotlight's local search: what in [ZenTaoSearchIndex] matches a query,
/// per kind, best match first (see [call]), and what a tab shows of it (see
/// [shown]).
///
/// A query matches an entry, best first, when it is: its number or login (a
/// leading `#` is ignored), the start of either, the start of its title, the
/// start of a word in it, inside it, or — for several words — when every word
/// is somewhere in it. Case and Vietnamese diacritics are ignored.
///
/// A number also offers to look it up on the server as a bug, task or story
/// of each account, for whichever of those is not synced.
class SearchZenTao {
  const SearchZenTao({
    this.ticketLimit = 8,
    this.groupLimit = 5,
    this.tabLimit = 50,
  });

  /// How many tickets, and how many of each other kind, the All tab shows.
  final int ticketLimit;
  final int groupLimit;

  /// How many of its kind a kind's own tab shows.
  final int tabLimit;

  static const _fold = FoldText();
  static const lookupTypes = ['bug', 'task', 'story'];
  static final _number = RegExp(r'^\d+$');
  static final _wordChar = RegExp(r'[a-z0-9]');

  ZenTaoSearchResults call(ZenTaoSearchIndex index, String query) {
    var q = _fold(query);
    if (q.startsWith('#')) q = q.substring(1).trim();
    if (q.isEmpty) return const ZenTaoSearchResults();
    final words = q.split(' ');
    final groups = {
      ZenTaoSearchKind.tickets: _rank(index.tickets, q, words),
      ZenTaoSearchKind.people: _rank(index.people, q, words),
      ZenTaoSearchKind.docs: _rank(index.docs, q, words),
      ZenTaoSearchKind.executions: _rank(index.executions, q, words),
      ZenTaoSearchKind.products: _rank(index.products, q, words),
      ZenTaoSearchKind.projects: _rank(index.projects, q, words),
    }..removeWhere((_, hits) => hits.isEmpty);
    return ZenTaoSearchResults(
      groups: groups,
      lookups: _number.hasMatch(q)
          ? _lookups(index.accounts, q, groups[ZenTaoSearchKind.tickets])
          : const [],
    );
  }

  /// What a tab shows of [results]: under a [kind] all its matches (and, for
  /// tickets, the look-ups); under All (null) the best few of each kind,
  /// tickets and their look-ups first.
  List<ZenTaoSearchHit> shown(
    ZenTaoSearchResults results,
    ZenTaoSearchKind? kind,
  ) => [
    for (final k in ZenTaoSearchKind.values)
      if (kind == null || kind == k) ...[
        ...results
            .of(k)
            .take(
              kind != null
                  ? tabLimit
                  : k == ZenTaoSearchKind.tickets
                  ? ticketLimit
                  : groupLimit,
            ),
        if (k == ZenTaoSearchKind.tickets) ...results.lookups,
      ],
  ];

  List<ZenTaoSearchHit> _rank(
    List<ZenTaoSearchEntry> entries,
    String q,
    List<String> words,
  ) {
    final found = <(int, ZenTaoSearchEntry)>[];
    for (final e in entries) {
      final tier = _tier(e, q, words);
      if (tier != null) found.add((tier, e));
    }
    found.sort((a, b) {
      final byTier = a.$1.compareTo(b.$1);
      if (byTier != 0) return byTier;
      final at = a.$2.at;
      final other = b.$2.at;
      if (at == null || other == null) return 0;
      return other.compareTo(at);
    });
    return [for (final (_, e) in found.take(tabLimit)) e.hit];
  }

  int? _tier(ZenTaoSearchEntry e, String q, List<String> words) {
    final key = e.key;
    if (key != null) {
      if (key == q) return 0;
      if (key.startsWith(q)) return 1;
    }
    final text = e.text;
    final at = text.indexOf(q);
    if (at == 0) return 2;
    if (at > 0) return _wordChar.hasMatch(text[at - 1]) ? 4 : 3;
    if (words.length > 1 && words.every(text.contains)) return 5;
    return null;
  }

  /// A look-up row for each account and type that has no synced ticket
  /// numbered [q] among [tickets].
  List<ZenTaoByIdHit> _lookups(
    List<ZenTaoSearchAccount> accounts,
    String q,
    List<ZenTaoSearchHit>? tickets,
  ) {
    final synced = {
      for (final hit in tickets ?? const <ZenTaoSearchHit>[])
        if (hit case ZenTaoTicketHit(
          :final ticket,
        ) when ticket.externalKey == q)
          '${ticket.accountId}:${ticket.externalType}',
    };
    final several = accounts.length > 1;
    return [
      for (final a in accounts)
        for (final type in lookupTypes)
          if (!synced.contains('${a.id}:$type'))
            ZenTaoByIdHit(
              accountId: a.id,
              type: type,
              id: q,
              accountLabel: several ? a.label : null,
            ),
    ];
  }
}
