import '../../../../core/domain/entities/provider_entity.dart';
import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/domain/usecases/find_ticket_due.dart';
import '../value_objects/zentao_fact.dart';

/// The facts of a ZenTao bug or task beyond the few its page shows first
/// (severity, priority, due, type, module) and its people: where it sits,
/// where it happens (a bug) or how it is planned (a task), and how it moved.
/// ZenTao's "nothing" values ('', '0', an empty date) count as unset.
class ListZenTaoTicketFacts {
  const ListZenTaoTicketFacts();

  ZenTaoFacts call(Ticket ticket) {
    final updated = _at(ticket.updatedAt);
    final entity = ticket.providerEntity;
    final List<(ZenTaoFactGroup, List<ZenTaoFactValue>)> all;
    switch (entity) {
      case ZenTaoBugEntity():
        all = [
          (
            ZenTaoFactGroup.where,
            [
              _text(ZenTaoFact.product, entity.productName ?? entity.product),
              _text(
                ZenTaoFact.execution,
                entity.executionName ?? entity.execution,
              ),
              _ref(ZenTaoFact.task, entity.task, entity.taskName),
              _ref(ZenTaoFact.story, entity.story, entity.storyTitle),
              _text(ZenTaoFact.branch, entity.branch),
              _text(ZenTaoFact.plan, entity.planName ?? entity.plan),
            ],
          ),
          (
            ZenTaoFactGroup.happens,
            [
              _text(ZenTaoFact.openedBuild, entity.openedBuild),
              _text(ZenTaoFact.os, entity.os),
              _text(ZenTaoFact.browser, entity.browser),
            ],
          ),
          (
            ZenTaoFactGroup.history,
            [
              _count(ZenTaoFact.reopened, entity.activatedCount),
              _when(ZenTaoFact.opened, entity.openedDate),
              _when(ZenTaoFact.resolved, entity.resolvedDate),
              _text(ZenTaoFact.resolution, entity.resolution),
              _text(ZenTaoFact.closedBy, entity.closedBy),
              _when(ZenTaoFact.closed, entity.closedDate),
              _when(ZenTaoFact.updated, entity.lastEditedDate ?? updated),
            ],
          ),
        ];
      case ZenTaoTaskEntity():
        all = [
          (
            ZenTaoFactGroup.where,
            [
              _text(
                ZenTaoFact.execution,
                entity.executionName ?? entity.execution,
              ),
              _ref(ZenTaoFact.story, entity.story, entity.storyTitle),
              _ref(ZenTaoFact.fromBug, entity.fromBug, null),
            ],
          ),
          (
            ZenTaoFactGroup.plan,
            [
              _hours(ZenTaoFact.estimate, entity.estimate),
              _when(
                ZenTaoFact.plannedStart,
                FindTicketDue.parseDay(entity.estStarted),
              ),
              _when(ZenTaoFact.started, entity.realStarted),
            ],
          ),
          (
            ZenTaoFactGroup.history,
            [
              _when(ZenTaoFact.opened, entity.openedDate),
              _when(ZenTaoFact.finished, entity.finishedDate),
              _text(ZenTaoFact.closedBy, entity.closedBy),
              _when(ZenTaoFact.closed, entity.closedDate),
              _when(ZenTaoFact.updated, entity.lastEditedDate ?? updated),
            ],
          ),
        ];
      default:
        return (groups: const [], unset: const []);
    }
    return (
      groups: [
        for (final (group, facts) in all)
          if (facts.any(_set)) (group, facts.where(_set).toList()),
      ],
      unset: [
        for (final (_, facts) in all)
          for (final f in facts)
            if (!_set(f)) f.fact,
      ],
    );
  }

  static bool _set(ZenTaoFactValue f) =>
      f.text != null || f.at != null || f.hours != null || f.count != null;

  static String? _clean(String? value) {
    final v = value?.trim();
    return v == null || v.isEmpty || v == '0' ? null : v;
  }

  static DateTime? _at(DateTime? at) => at == null || at.year < 1 ? null : at;

  static ZenTaoFactValue _text(ZenTaoFact fact, String? text) =>
      (fact: fact, text: _clean(text), at: null, hours: null, count: null);

  /// A linked ticket: "#id title", or the id alone.
  static ZenTaoFactValue _ref(ZenTaoFact fact, String? id, String? title) {
    final key = _clean(id);
    final name = _clean(title);
    final text = key == null ? null : (name == null ? '#$key' : '#$key $name');
    return (fact: fact, text: text, at: null, hours: null, count: null);
  }

  static ZenTaoFactValue _when(ZenTaoFact fact, DateTime? at) =>
      (fact: fact, text: null, at: _at(at), hours: null, count: null);

  static ZenTaoFactValue _hours(ZenTaoFact fact, double? hours) => (
    fact: fact,
    text: null,
    at: null,
    hours: hours == null || hours <= 0 ? null : hours,
    count: null,
  );

  static ZenTaoFactValue _count(ZenTaoFact fact, int? count) => (
    fact: fact,
    text: null,
    at: null,
    hours: null,
    count: count == null || count <= 0 ? null : count,
  );
}
