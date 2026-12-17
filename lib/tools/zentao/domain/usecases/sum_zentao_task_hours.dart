import '../../../../core/domain/entities/provider_entity.dart';

/// A task's hours: logged so far, still left, and its estimate.
typedef ZenTaoTaskHours = ({double logged, double left, double estimate});

/// How a task's hours stand: what was logged, what is left while it is still
/// being worked on (nothing once it is done), and the estimate; nothing
/// negative.
class SumZenTaoTaskHours {
  const SumZenTaoTaskHours();

  ZenTaoTaskHours call(ZenTaoTaskEntity task, {required bool open}) => (
    logged: _hours(task.consumed),
    left: open ? _hours(task.left) : 0,
    estimate: _hours(task.estimate),
  );

  static double _hours(double? value) => value == null || value < 0 ? 0 : value;
}
