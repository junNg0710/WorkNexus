import '../../../../core/domain/entities/provider_entity.dart';
import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/domain/value_objects/priority.dart';

/// The hours put into a task and the hours it still needs.
typedef TicketHours = ({double logged, double left});

/// What a ZenTao bug or task card says under its title, each part null (or
/// empty) when ZenTao did not say it.
typedef TicketFacts = ({
  bool bug,
  int? severity,
  Priority priority,

  /// The module's id; ZenTao's "no module" (`0`) is none.
  String? module,

  /// ZenTao's code for the kind of bug or task (`codeerror`, `devel`).
  String? type,

  /// Where a bug happened: its systems (`android`, `ios`) and browser
  /// codes, and the build it was found in (`trunk` or a name).
  List<String> systems,
  String? browser,
  String? build,
  String? openedBy,
  DateTime? openedAt,
  TicketHours? hours,

  /// How many subtasks a parent task has.
  int subtasks,
});

/// Reads [TicketFacts] from a ZenTao bug or task; null for any other ticket.
class DescribeTicketFacts {
  const DescribeTicketFacts();

  TicketFacts? call(Ticket ticket) => switch (ticket.providerEntity) {
    final ZenTaoBugEntity e => (
      bug: true,
      severity: switch (e.severity ?? ticket.severity) {
        final level? when level > 0 => level,
        _ => null,
      },
      priority: ticket.priority,
      module: _module(e.module),
      type: _text(e.bugType),
      systems: [
        for (final os in (e.os ?? '').split(','))
          if (os.trim().isNotEmpty && os.trim() != 'all') os.trim(),
      ],
      browser: switch (_text(e.browser)) {
        'all' => null,
        final browser => browser,
      },
      build: _text(e.openedBuild),
      openedBy: _text(e.openedBy),
      openedAt: e.openedDate,
      hours: null,
      subtasks: 0,
    ),
    final ZenTaoTaskEntity e => (
      bug: false,
      severity: null,
      priority: ticket.priority,
      module: _module(e.module),
      type: _text(e.taskType),
      systems: const [],
      browser: null,
      build: null,
      openedBy: null,
      openedAt: null,
      hours: _hours(e.consumed, e.left),
      subtasks: e.subtasks.length,
    ),
    _ => null,
  };

  /// How much of the work is done, 0 to 1.
  static double share(TicketHours hours) {
    final total = hours.logged + hours.left;
    return total <= 0 ? 0 : (hours.logged / total).clamp(0, 1);
  }

  static String? _text(String? value) {
    final text = value?.trim() ?? '';
    return text.isEmpty ? null : text;
  }

  static String? _module(String? id) => switch (_text(id)) {
    null || '0' => null,
    final id => id,
  };

  /// A task that was never estimated nor worked on has no hours to show.
  static TicketHours? _hours(double? logged, double? left) {
    final done = logged ?? 0;
    final rest = left ?? 0;
    if (done <= 0 && rest <= 0) return null;
    return (logged: done, left: rest);
  }
}
