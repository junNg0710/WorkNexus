import 'package:flutter/material.dart';

import '../../../../core/domain/entities/ticket.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/usecases/list_zentao_ticket_people.dart';
import '../../domain/value_objects/ticket_role.dart';
import 'people_stack.dart';

/// The faces of who has [ticket], who opened it and who resolved or
/// finished it, on a card or a row; [ring] is the colour behind them.
class ZenTaoCardPeople extends StatelessWidget {
  const ZenTaoCardPeople({super.key, required this.ticket, required this.ring});

  final Ticket ticket;
  final Color ring;

  @override
  Widget build(BuildContext context) {
    final l = AppL10n.of(context);
    const people = ListZenTaoTicketPeople();
    final task = (ticket.externalType ?? '').toLowerCase() == 'task';
    StackPerson named(TicketRolePerson p) => (
      role: switch (p.role) {
        TicketRole.assignee => l.ticketRoleAssignee,
        TicketRole.opener => l.ticketRoleOpener,
        TicketRole.finisher =>
          task ? l.ticketRoleFinisher : l.ticketRoleResolver,
      },
      who: p.handle ?? p.name,
    );
    return PeopleStack(
      accountId: ticket.accountId,
      faces: [for (final p in people.stack(ticket)) named(p)],
      roles: [for (final p in people.roles(ticket)) named(p)],
      ring: ring,
      nobody: l.ticketUnassigned,
    );
  }
}
