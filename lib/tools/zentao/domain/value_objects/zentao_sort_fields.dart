import '../../../../core/domain/value_objects/ticket_sort.dart';

/// What a ZenTao page can be ordered by, in the Sort menu's order. Status
/// orders the list only: on the board each column is one status.
List<TicketSortField> zenTaoSortFields({
  required bool bugs,
  required bool list,
}) => [
  TicketSortField.priority,
  if (bugs) TicketSortField.severity,
  if (list) TicketSortField.status,
  bugs ? TicketSortField.resolution : TicketSortField.left,
  TicketSortField.due,
  TicketSortField.updated,
  TicketSortField.id,
  TicketSortField.title,
  TicketSortField.assignee,
];
