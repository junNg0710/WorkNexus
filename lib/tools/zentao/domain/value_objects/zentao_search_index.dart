import '../entities/zentao_search_hit.dart';

/// A ZenTao account Spotlight searches; [label] names it in a row when there
/// are several.
typedef ZenTaoSearchAccount = ({String id, String label});

/// One searchable thing, with its text already folded (see `FoldText`) so a
/// keystroke only compares.
class ZenTaoSearchEntry {
  const ZenTaoSearchEntry(this.hit, {required this.text, this.key, this.at});

  final ZenTaoSearchHit hit;

  /// The folded title or name.
  final String text;

  /// The folded handle it is known by (a ticket's number, a person's login),
  /// matched before its title.
  final String? key;

  /// When it last changed; the newer of two equal matches comes first.
  final DateTime? at;
}

/// What Spotlight searches: one list per kind, in the order results show
/// them. Built once per change of the data (see `BuildZenTaoSearchIndex`).
class ZenTaoSearchIndex {
  const ZenTaoSearchIndex({
    this.accounts = const [],
    this.tickets = const [],
    this.people = const [],
    this.docs = const [],
    this.executions = const [],
    this.products = const [],
    this.projects = const [],
  });

  /// The accounts a typed number can be looked up on.
  final List<ZenTaoSearchAccount> accounts;
  final List<ZenTaoSearchEntry> tickets;
  final List<ZenTaoSearchEntry> people;
  final List<ZenTaoSearchEntry> docs;
  final List<ZenTaoSearchEntry> executions;
  final List<ZenTaoSearchEntry> products;
  final List<ZenTaoSearchEntry> projects;
}
