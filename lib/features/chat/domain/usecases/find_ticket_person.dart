import '../../../../core/domain/entities/provider_entity.dart';
import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/domain/value_objects/provider_type.dart';
import '../value_objects/ticket_person.dart';

/// Who to name on a linked ticket's card: the assignee of a ZenTao bug, task
/// or story (a login), whoever an issue is assigned to (names), else the
/// author of it or of a merge request (a name). Null when nobody is set. [me]
/// is the user's own login or name there.
class FindTicketPerson {
  const FindTicketPerson();

  TicketPerson? call(Ticket ticket, {String? me}) {
    if (_issueAssignees(ticket) case (:final names, :final logins)?) {
      return (
        name: names.join(', '),
        isMe:
            names.length == 1 && [...names, ...logins].any((n) => _same(n, me)),
        opened: false,
      );
    }
    final opened = ticket.providerType != ProviderType.zentao;
    final name = switch (ticket.providerEntity) {
      GitLabItemEntity(:final author) => author,
      GitHubItemEntity(:final author) => author,
      _ => ticket.assignee,
    }?.trim();
    // ZenTao hands a closed ticket to a made-up user.
    if (name == null || name.isEmpty || name.toLowerCase() == 'closed') {
      return null;
    }
    return (name: name, isMe: _same(name, me), opened: opened);
  }

  static bool _same(String name, String? me) =>
      me != null && name.toLowerCase() == me.trim().toLowerCase();

  static ({List<String> names, List<String> logins})? _issueAssignees(
    Ticket ticket,
  ) {
    if (ticket.externalType?.toLowerCase() != 'issue') return null;
    return switch (ticket.providerEntity) {
      GitLabItemEntity(:final assignees, :final assigneeLogins) ||
      GitHubItemEntity(
        :final assignees,
        :final assigneeLogins,
      ) when assignees.isNotEmpty => (names: assignees, logins: assigneeLogins),
      _ => null,
    };
  }

  /// Hours a running task still needs, when someone put a number on it.
  static double? hoursLeft(Ticket ticket) => switch (ticket.providerEntity) {
    // A parent's hours are its subtasks'.
    ZenTaoTaskEntity(:final left?, isParent: false)
        when left > 0 &&
            const {
              'wait',
              'doing',
              'pause',
            }.contains(ticket.providerStatus.trim().toLowerCase()) =>
      left,
    _ => null,
  };
}
