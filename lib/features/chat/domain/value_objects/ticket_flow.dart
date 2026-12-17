/// A stage a bug, a task or a merge request passes through.
enum TicketStep {
  notConfirmed,
  confirmed,
  resolved,
  closed,
  notStarted,
  doing,
  paused,
  done,
  canceled,
  inReview,
  approved,
  merged,
}

/// How pressing a ticket's stage is; the card takes its colour from it.
enum TicketTone {
  /// Nobody has looked at it yet (a bug not confirmed).
  fresh,

  /// Being worked on or reviewed.
  active,

  /// Put aside: a paused task, or a bug resolved without a fix.
  paused,

  /// The work is done, or approved.
  settled,

  /// Not started yet, or over and done with.
  quiet,
}

/// Where a ticket is on its way: the [steps] it goes through, the [current]
/// one, and whether it still needs someone ([open]).
typedef TicketFlow = ({
  List<TicketStep> steps,
  int current,
  TicketTone tone,
  bool open,
});

/// Who a ticket waits on: their login or name, and whether it is the user.
typedef TicketPerson = ({String name, bool isMe, bool opened});
