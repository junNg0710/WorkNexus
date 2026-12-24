/// A column a ZenTao list can show beside the ticket's number and title.
enum ZenTaoListColumn {
  status,
  severity,
  priority,
  people,
  type,
  resolution,
  sprint,
  hours,
  due,
  updated,
}

/// A page's columns in order, each with the width of the list's room from
/// which it shows unless the reader turns it on or off.
typedef ZenTaoListColumnRule = ({ZenTaoListColumn column, double from});

const zenTaoBugListColumns = <ZenTaoListColumnRule>[
  (column: ZenTaoListColumn.status, from: 0),
  (column: ZenTaoListColumn.severity, from: 0),
  (column: ZenTaoListColumn.priority, from: 0),
  (column: ZenTaoListColumn.people, from: 0),
  (column: ZenTaoListColumn.type, from: 1300),
  (column: ZenTaoListColumn.resolution, from: 880),
  (column: ZenTaoListColumn.due, from: 0),
  (column: ZenTaoListColumn.updated, from: 1000),
];

const zenTaoTaskListColumns = <ZenTaoListColumnRule>[
  (column: ZenTaoListColumn.status, from: 0),
  (column: ZenTaoListColumn.priority, from: 0),
  (column: ZenTaoListColumn.people, from: 0),
  (column: ZenTaoListColumn.sprint, from: 980),
  (column: ZenTaoListColumn.hours, from: 860),
  (column: ZenTaoListColumn.due, from: 0),
  (column: ZenTaoListColumn.updated, from: 1300),
];
