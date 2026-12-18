import '../entities/zentao_search_hit.dart';
import 'zentao_search_kind.dart';

/// Everything a query matched locally (chat messages and the servers are
/// searched apart): the matches of each kind, best first, and the numbers to
/// look up on the server.
class ZenTaoSearchResults {
  const ZenTaoSearchResults({this.groups = const {}, this.lookups = const []});

  /// Kinds without a match are left out.
  final Map<ZenTaoSearchKind, List<ZenTaoSearchHit>> groups;

  /// "Open #ID" rows, shown with the tickets.
  final List<ZenTaoByIdHit> lookups;

  List<ZenTaoSearchHit> of(ZenTaoSearchKind kind) => groups[kind] ?? const [];

  /// Whether [kind] has anything to show (for tickets, a look-up counts).
  bool has(ZenTaoSearchKind kind) =>
      of(kind).isNotEmpty ||
      (kind == ZenTaoSearchKind.tickets && lookups.isNotEmpty);
}
