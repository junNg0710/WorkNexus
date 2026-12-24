import '../../../../core/domain/entities/provider_entity.dart';
import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/domain/usecases/describe_ticket_flow.dart';
import '../value_objects/ticket_role.dart';

/// The people of a ZenTao bug or task: who it is with, who opened it, and who
/// resolved (a bug) or finished (a task) it.
class ListZenTaoTicketPeople {
  const ListZenTaoTicketPeople();

  /// Each role with its person, in that order. The assignee is always there,
  /// unassigned or not; the others only when the ticket names them.
  List<TicketRolePerson> roles(Ticket ticket) => [
    for (final person in all(ticket))
      if (person.role == TicketRole.assignee ||
          person.handle != null ||
          person.name != null)
        person,
  ];

  /// All three roles in order, each with its person or nobody (no handle and
  /// no name): the row of people a ticket's page shows.
  List<TicketRolePerson> all(Ticket ticket) {
    final entity = ticket.providerEntity;
    final (
      openerHandle,
      openerName,
      finisherHandle,
      finisherName,
    ) = switch (entity) {
      ZenTaoBugEntity() => (
        entity.openedByHandle,
        entity.openedBy,
        entity.resolvedByHandle,
        entity.resolvedBy,
      ),
      ZenTaoTaskEntity() => (
        entity.openedByHandle,
        entity.openedBy,
        entity.finishedByHandle,
        entity.finishedBy,
      ),
      _ => (null, null, null, null),
    };
    return [
      (role: TicketRole.assignee, handle: _clean(ticket.assignee), name: null),
      (
        role: TicketRole.opener,
        handle: _clean(openerHandle),
        name: _clean(openerName),
      ),
      (
        role: TicketRole.finisher,
        handle: _clean(finisherHandle),
        name: _clean(finisherName),
      ),
    ];
  }

  /// The same people once each, for a stack of faces: the first role a
  /// person has decides their place. An open ticket nobody has starts with
  /// the empty assignee slot; a finished one leaves it out.
  List<TicketRolePerson> stack(Ticket ticket) {
    final open = const DescribeTicketFlow()(ticket)?.open ?? true;
    final seen = <String>{};
    final faces = <TicketRolePerson>[];
    for (final person in roles(ticket)) {
      final key = (person.handle ?? person.name)?.toLowerCase();
      if (key == null ? open : seen.add(key)) faces.add(person);
    }
    return faces;
  }

  /// The account ZenTao hands a closed ticket to.
  static const _closedAccount = 'closed';

  /// Null for nobody: an empty value, or the account ZenTao gives a closed
  /// ticket.
  static String? _clean(String? value) {
    final v = value?.trim();
    if (v == null || v.isEmpty || v == _closedAccount) return null;
    return v;
  }
}
