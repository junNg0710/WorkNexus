/// What a page's Recent shows: the recent products or executions, newest
/// first, without those the pane already lists above ([shown]: pinned or
/// current) or can no longer show, at most [show] of them.
class PickRecentScopes {
  const PickRecentScopes({this.show = 5});

  final int show;

  List<T> call<T>(List<T> recent, {required bool Function(T) shown}) =>
      recent.where((x) => !shown(x)).take(show).toList();
}
