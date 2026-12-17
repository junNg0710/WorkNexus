import '../../../../core/domain/value_objects/ticket_sort.dart';
import '../value_objects/zentao_list_group.dart';

/// How a list is grouped, and whether status grouping was set aside for an
/// order by status ([loose]).
typedef ZenTaoListGrouping = ({ZenTaoListGroup group, bool loose});

/// The grouping a list takes when its order changes to [field]. Ordering by
/// status means nothing under a single status, so it takes the list out of
/// status grouping; the next other order puts that grouping back.
class RegroupZenTaoListForSort {
  const RegroupZenTaoListForSort();

  ZenTaoListGrouping call(ZenTaoListGrouping now, TicketSortField field) {
    final byStatus = field == TicketSortField.status;
    if (byStatus && now.group == ZenTaoListGroup.status) {
      return (group: ZenTaoListGroup.none, loose: true);
    }
    if (!byStatus && now.loose) {
      return (group: ZenTaoListGroup.status, loose: false);
    }
    return now;
  }
}
