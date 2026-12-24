/// How a ZenTao list gathers its rows: under each status, under each person
/// it is assigned to (open tickets only), or all in one run.
enum ZenTaoListGroup { status, assignee, none }
