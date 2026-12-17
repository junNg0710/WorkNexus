import '../entities/chat_user.dart';
import '../value_objects/chat_presence.dart';

/// How many of [memberIds] are connected, whatever they are busy with.
class CountOnlineMembers {
  const CountOnlineMembers();

  int call(Iterable<int> memberIds, Map<int, ChatUser> users) =>
      memberIds.where((id) {
        final status = users[id]?.status;
        return status != null &&
            ChatPresence.fromStatus(status) != ChatPresence.offline;
      }).length;
}
