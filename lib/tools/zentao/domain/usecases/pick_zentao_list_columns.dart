import '../value_objects/zentao_list_column.dart';
import '../value_objects/zentao_list_group.dart';

/// Which columns a ZenTao list shows, and which the reader can turn on or
/// off: every column of the page but the one its rows are grouped by (under
/// a status there is no Status column).
class PickZenTaoListColumns {
  const PickZenTaoListColumns();

  /// The columns the reader can turn on or off, each with whether it shows:
  /// the reader's own choice in [overrides], else whether [room] (the list's
  /// width) reaches the column's rule. Rows not grouped have no bands to name
  /// their status, so the Status column ([statusRoom] wide) takes its room
  /// first.
  List<({ZenTaoListColumn column, bool shown})> call({
    required bool bugs,
    required double room,
    required ZenTaoListGroup group,
    required double statusRoom,
    Map<ZenTaoListColumn, bool> overrides = const {},
  }) {
    final rules = bugs ? zenTaoBugListColumns : zenTaoTaskListColumns;
    final space = group == ZenTaoListGroup.none ? room - statusRoom : room;
    return [
      for (final rule in rules)
        if (!(group == ZenTaoListGroup.status &&
            rule.column == ZenTaoListColumn.status))
          (
            column: rule.column,
            shown: overrides[rule.column] ?? space >= rule.from,
          ),
    ];
  }
}
