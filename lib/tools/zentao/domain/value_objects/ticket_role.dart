/// What a person is to a ZenTao bug or task.
enum TicketRole {
  /// Who it is with now.
  assignee,

  /// Who opened it.
  opener,

  /// Who resolved the bug or finished the task.
  finisher,
}

/// A person in a [role] on a ticket: their login when known, else the name
/// the ticket carries. Both null is the assignee slot of an unassigned one.
typedef TicketRolePerson = ({TicketRole role, String? handle, String? name});
