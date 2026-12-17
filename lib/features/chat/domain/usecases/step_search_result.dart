/// Which result of a search comes next when the user steps through them.
class StepSearchResult {
  const StepSearchResult();

  /// The place, among [count] results newest first, [by] places older
  /// (positive) or newer than the one [at] (negative when none was gone to:
  /// then the newest, or stepping to newer ones the oldest). Goes round at the
  /// ends; but with [hasMore] older ones not loaded yet it goes on to them, so
  /// it may be [count] or more. Null when there are no results.
  int? call({
    required int count,
    required int at,
    required int by,
    required bool hasMore,
  }) {
    if (count == 0) return null;
    if (at < 0) return by > 0 ? 0 : count - 1;
    final next = at + by;
    return hasMore && next >= count ? next : next % count;
  }
}
