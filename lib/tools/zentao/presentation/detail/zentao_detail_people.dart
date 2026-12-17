import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/navigation/person_chip.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/usecases/list_zentao_ticket_people.dart';
import '../../domain/value_objects/ticket_role.dart';
import '../widgets/person_face.dart';
import 'zentao_action_items.dart';

/// Narrower than this a person shares no row with another.
const double _kPersonMin = 146;

/// Who has a ticket, who opened it and who resolved (a bug) or finished (a
/// task) it, by name under the title. Assigned to opens the list to give it
/// to someone else; the others open a chat with that person.
class ZenTaoDetailPeople extends StatelessWidget {
  const ZenTaoDetailPeople({super.key, required this.ticket});

  final Ticket ticket;

  @override
  Widget build(BuildContext context) {
    final people = const ListZenTaoTicketPeople().all(ticket);
    return LayoutBuilder(
      builder: (context, constraints) {
        final across = (constraints.maxWidth / _kPersonMin).floor().clamp(
          1,
          people.length,
        );
        final width = constraints.maxWidth / across;
        return Wrap(
          runSpacing: context.spacing.xs,
          children: [
            for (final person in people)
              SizedBox(
                width: width,
                child: _Person(ticket: ticket, person: person),
              ),
          ],
        );
      },
    );
  }
}

class _Person extends ConsumerWidget {
  const _Person({required this.ticket, required this.person});

  final Ticket ticket;
  final TicketRolePerson person;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppL10n.of(context);
    final who = person.handle ?? person.name;
    final bug = (ticket.externalType ?? '').toLowerCase() == 'bug';
    final role = switch (person.role) {
      TicketRole.assignee => l.ticketRoleAssignee,
      TicketRole.opener => l.ticketRoleOpener,
      TicketRole.finisher => bug ? l.ticketRoleResolver : l.ticketRoleFinisher,
    };
    if (person.role == TicketRole.assignee) {
      final canAssign = listZenTaoActionItems(context, ref, ticket).canAssign;
      return _Block(
        ticket: ticket,
        role: role,
        who: who,
        nobody: l.ticketUnassigned,
        trailing: canAssign ? LucideIcons.chevronDown300 : null,
        tooltip: l.ticketReassign,
        onTap: canAssign ? () => assignZenTaoTicket(context, ticket) : null,
      );
    }
    final nobody = l.ticketNobodyYet;
    final link = ref.watch(personChatLinkBuilderProvider);
    if (who == null || link == null) {
      return _Block(ticket: ticket, role: role, who: who, nobody: nobody);
    }
    return link(
      context,
      accountId: ticket.accountId,
      name: who,
      builder: (openChat) => _Block(
        ticket: ticket,
        role: role,
        who: who,
        nobody: nobody,
        trailing: openChat == null ? null : LucideIcons.messageCircle300,
        showTrailingOnHover: true,
        tooltip: l.chatWithPerson(person.name ?? who),
        onTap: openChat,
      ),
    );
  }
}

class _Block extends ConsumerStatefulWidget {
  const _Block({
    required this.ticket,
    required this.role,
    required this.who,
    required this.nobody,
    this.trailing,
    this.showTrailingOnHover = false,
    this.tooltip,
    this.onTap,
  });

  final Ticket ticket;
  final String role;
  final String? who;
  final String nobody;
  final IconData? trailing;
  final bool showTrailingOnHover;
  final String? tooltip;
  final VoidCallback? onTap;

  @override
  ConsumerState<_Block> createState() => _BlockState();
}

class _BlockState extends ConsumerState<_Block> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = context.spacing;
    final t = context.typography;
    final who = widget.who;
    final nameOf = ref.watch(personNameBuilderProvider);
    final style = t.bodyStrong.copyWith(
      fontWeight: FontWeight.w600,
      color: who == null ? c.textSecondary : c.textPrimary,
    );
    final trailing = widget.trailing;
    final block = Padding(
      padding: EdgeInsets.symmetric(horizontal: s.md, vertical: s.sm),
      child: Row(
        spacing: s.lg,
        children: [
          PersonFace(
            accountId: widget.ticket.accountId,
            who: who,
            diameter: context.sizes.detailFace,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.role,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.bodySm.copyWith(color: c.textSecondary),
                ),
                Row(
                  spacing: s.xs,
                  children: [
                    Flexible(
                      child: switch ((who, nameOf)) {
                        (null, _) => Text(widget.nobody, style: style),
                        (final who?, final nameOf?) => nameOf(
                          context,
                          accountId: widget.ticket.accountId,
                          name: who,
                          style: style,
                        ),
                        (final who?, null) => Text(
                          who,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: style,
                        ),
                      },
                    ),
                    if (trailing != null &&
                        (!widget.showTrailingOnHover || _hover))
                      Icon(
                        trailing,
                        size: context.sizes.iconSm,
                        color: c.textSecondary,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
    final onTap = widget.onTap;
    if (onTap == null) return block;
    return Tooltip(
      message: widget.tooltip ?? '',
      waitDuration: const Duration(milliseconds: 400),
      child: InkWell(
        mouseCursor: WidgetStateMouseCursor.clickable,
        borderRadius: BorderRadius.circular(context.radii.md),
        onHover: (on) => setState(() => _hover = on),
        onTap: onTap,
        child: block,
      ),
    );
  }
}
