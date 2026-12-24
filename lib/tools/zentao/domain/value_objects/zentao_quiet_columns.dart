import '../../../../core/domain/value_objects/zentao_bug_column.dart';
import '../../../../core/domain/value_objects/zentao_task_column.dart';

/// Statuses rarely worked on. Their board columns and list bands start
/// folded while they hold tickets (nothing folds for being empty), and a
/// list grouped by person, which shows open tickets only, never loads them.
const zenTaoQuietColumns = <Enum>{
  ZenTaoBugColumn.postponed,
  ZenTaoBugColumn.nonFix,
  ZenTaoBugColumn.closed,
  ZenTaoTaskColumn.closed,
  ZenTaoTaskColumn.canceled,
};

/// Resolutions that say nothing a bug's card or row needs to spell out:
/// any other (by design, duplicate, won't fix…) is shown as why it was let
/// go.
const zenTaoPlainResolutions = {'fixed', 'postponed'};
