import '../../domain/entities/zentao_server_match.dart';

/// The kinds of match Spotlight can open; ZenTao's search finds many more
/// (test cases, builds, releases…).
const _openable = {'bug', 'task', 'story', 'doc'};

/// The matches on a `search-index` page for [accountId], best first; null
/// when [payload] is not that page (a login page, an error).
///
/// `results` is keyed by search-index row, in rank order — or an empty list
/// when nothing matched. Each row names its object (`objectType`,
/// `objectID`); its `title` and `summary` are the index's lossy copy
/// (lower-cased, punctuation dropped, non-ASCII words split), so they are not
/// read.
List<ZenTaoServerMatch>? mapZenTaoSearchIndex(
  Object? payload, {
  required String accountId,
}) {
  if (payload is! Map || !payload.containsKey('results')) return null;
  final rows = switch (payload['results']) {
    final Map<dynamic, dynamic> byRow => byRow.values,
    final List<dynamic> list => list,
    _ => null,
  };
  if (rows == null) return null;
  final seen = <String>{};
  return [
    for (final row in rows)
      if (row case {
        'objectType': final String type,
        'objectID': final Object id,
      } when _openable.contains(type) && seen.add('$type:$id'))
        ZenTaoServerMatch(accountId: accountId, type: type, id: '$id'),
  ];
}
