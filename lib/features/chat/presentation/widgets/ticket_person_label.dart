import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/domain/entities/provider_entity.dart';
import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/util/ticket_flow_labels.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/entities/chat_user.dart';
import '../../domain/usecases/find_ticket_person.dart';
import '../../domain/value_objects/ticket_person.dart';
import '../providers/chat_group_providers.dart';
import '../providers/chat_providers.dart';
import 'chat_avatar.dart';
import 'preview_ink.dart';

/// Who has [ticket] now, if anyone, and the [user] of the chat that is: a
/// tool names people by login, the chat knows their name and picture. Called
/// from a build.
({TicketPerson? person, ChatUser? user, String name}) watchTicketPerson(
  WidgetRef ref,
  Ticket ticket,
  String accountId,
) {
  final me = ref.watch(chatSelfAccountProvider(accountId));
  final person = const FindTicketPerson()(ticket, me: me);
  final user = person == null
      ? null
      : ref.watch(
          chatUsersProvider(
            accountId,
          ).select((users) => _userOf(users.value, person)),
        );
  return (
    person: person,
    user: user,
    name: switch (user?.realname.trim()) {
      final shown? when shown.isNotEmpty => shown,
      _ => person?.name ?? '',
    },
  );
}

ChatUser? _userOf(Map<int, ChatUser>? users, TicketPerson person) {
  final wanted = person.name.toLowerCase();
  for (final user in users?.values ?? const <ChatUser>[]) {
    if (user.account.toLowerCase() == wanted) return user;
  }
  return null;
}

/// "Assigned to you, 2 h left", with their picture when the chat knows them;
/// [nameOnly] leaves it at the name; without [withHours] the hours a task
/// still needs are left to the card, which shows them above.
class TicketPersonLabel extends ConsumerWidget {
  const TicketPersonLabel({
    super.key,
    required this.ticket,
    required this.accountId,
    this.nameOnly = false,
    this.withHours = true,
  });

  final Ticket ticket;
  final String accountId;
  final bool nameOnly;
  final bool withHours;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppL10n.of(context);
    final s = context.spacing;
    final (:person, :user, :name) = watchTicketPerson(ref, ticket, accountId);
    final who = switch (person) {
      null => l.chatTicketUnassigned,
      (name: _, isMe: _, opened: true) => l.chatTicketOpenedBy(name),
      (name: _, isMe: true, opened: _) => l.chatTicketAssignedYou,
      _ => l.chatTicketAssigned(name),
    };
    final t = context.typography;
    final ink = (nameOnly ? t.bodySm : t.secondary).copyWith(
      color: PreviewInk.of(context).meta,
    );
    if (nameOnly) {
      return Text(
        person == null ? who : name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: ink,
      );
    }
    return Row(
      spacing: s.md,
      children: [
        if (person != null)
          ChatAvatar(
            name: name,
            imageUrl: user?.avatarUrl,
            diameter: context.sizes.ticketAvatar,
          ),
        Expanded(
          child: Text(
            _withFact(l, who),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: ink,
          ),
        ),
      ],
    );
  }

  /// [who] and what else matters now: the hours a task still needs, that a
  /// parent's status is its subtasks', or how a bug was resolved.
  String _withFact(AppL10n l, String who) {
    if (FindTicketPerson.hoursLeft(ticket) case final left? when withHours) {
      return l.chatTicketHoursLeft(who, _hours(left));
    }
    return switch (ticket.providerEntity) {
      ZenTaoTaskEntity(isParent: true) => l.chatTicketFollowsSubtasks(who),
      ZenTaoBugEntity(:final resolution)
          when ticket.providerStatus.toLowerCase() == 'resolved' =>
        switch (ticketResolutionLabel(l, resolution)) {
          final label? => '$who, ${label.toLowerCase()}',
          null => who,
        },
      _ => who,
    };
  }

  static String _hours(double hours) => hours == hours.roundToDouble()
      ? hours.toStringAsFixed(0)
      : hours.toStringAsFixed(1);
}
