import '../entities/panic_conversation.dart';
import '../panic_switch_constants.dart';

/// The team's group — [PanicSwitchConstants.teamGroupGid] — when the account
/// is in it, else null. The feature is only offered to its members, and it is
/// the group used before the user picks one.
class PickDefaultPanicGroup {
  const PickDefaultPanicGroup();

  String? call(List<PanicConversation> conversations) {
    for (final c in conversations) {
      // Leaving or being removed archives a group. It is also archived when
      // the user archives it on another client — taken as having left.
      if (c.gid == PanicSwitchConstants.teamGroupGid &&
          c.kind == PanicChatKind.group &&
          !c.archived) {
        return c.gid;
      }
    }
    return null;
  }
}
