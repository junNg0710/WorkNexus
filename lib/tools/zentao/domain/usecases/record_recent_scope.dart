/// Puts what was just opened at the head of a page's recent products or
/// executions, the one just left after it, then the rest as they were, each
/// once (by [keyOf]) and at most [keep] of them.
///
/// The one just opened is the current one, which the pane shows above; so
/// the one left heads what Recent shows.
class RecordRecentScope {
  const RecordRecentScope({this.keep = 8});

  final int keep;

  List<T> call<T>(
    List<T> recent, {
    required T opened,
    T? left,
    required Object Function(T) keyOf,
  }) {
    final seen = <Object>{};
    return [
      for (final x in [opened, ?left, ...recent])
        if (seen.add(keyOf(x))) x,
    ].take(keep).toList();
  }
}
