import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/features/chat/domain/entities/chat_user.dart';
import 'package:work_nexus/features/chat/domain/usecases/count_online_members.dart';

ChatUser _user(int id, String? status) => ChatUser(
  accountId: 'a',
  userId: id,
  account: 'u$id',
  realname: 'u$id',
  status: status,
);

void main() {
  test('counts everyone connected, busy or not', () {
    final users = {
      1: _user(1, 'online'),
      2: _user(2, 'busy'),
      3: _user(3, 'offline'),
      4: _user(4, null),
    };
    expect(const CountOnlineMembers()([1, 2, 3, 4, 5], users), 2);
  });
}
