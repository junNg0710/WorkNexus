import '../entities/chat_user.dart';

/// A group's members in the order to list them: the owner, then the admins,
/// then everyone else, each part as the server gave it.
class OrderChatMembers {
  const OrderChatMembers();

  List<int> call(
    Iterable<int> memberIds,
    Map<int, ChatUser> users, {
    required String? ownerAccount,
    required Iterable<int> adminIds,
  }) {
    final admins = adminIds.toSet();
    int rank(int id) => switch (users[id]?.account) {
      final account? when account == ownerAccount => 0,
      _ when admins.contains(id) => 1,
      _ => 2,
    };
    return [
      for (var r = 0; r <= 2; r++) ...memberIds.where((id) => rank(id) == r),
    ];
  }
}
