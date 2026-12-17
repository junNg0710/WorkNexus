/// A fact of a ZenTao bug or task shown under "more details" on its page.
enum ZenTaoFact {
  product,
  execution,
  task,
  story,
  fromBug,
  branch,
  plan,
  openedBuild,
  os,
  browser,
  estimate,
  plannedStart,
  started,
  reopened,
  opened,
  resolved,
  resolution,
  finished,
  closedBy,
  closed,
  updated,
}

/// How the facts are grouped: where the ticket sits, where a bug happens or
/// how a task is planned, and how it moved.
enum ZenTaoFactGroup { where, happens, plan, history }

/// One fact with its value, in the one field that fits it: a [text], a
/// moment ([at]), a number of [hours] or a [count].
typedef ZenTaoFactValue = ({
  ZenTaoFact fact,
  String? text,
  DateTime? at,
  double? hours,
  int? count,
});

/// The facts of a ticket by group, in the order shown, each group holding
/// only facts with a value; [unset] names the rest.
typedef ZenTaoFacts = ({
  List<(ZenTaoFactGroup, List<ZenTaoFactValue>)> groups,
  List<ZenTaoFact> unset,
});
