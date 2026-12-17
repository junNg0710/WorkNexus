import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/features/chat/domain/entities/chat_user.dart';
import 'package:work_nexus/features/chat/domain/usecases/order_chat_members.dart';

ChatUser _user(int id, String account) =>
    ChatUser(accountId: 'a', userId: id, account: account, realname: account);

void main() {
  final users = {
    1: _user(1, 'an'),
    2: _user(2, 'bao'),
    3: _user(3, 'chi'),
    4: _user(4, 'dung'),
  };

  test('the owner, then the admins, then the rest as they came', () {
    expect(
      const OrderChatMembers()(
        [1, 2, 3, 4],
        users,
        ownerAccount: 'dung',
        adminIds: const [3],
      ),
      [4, 3, 1, 2],
    );
  });

  test('keeps someone whose profile is not known yet', () {
    expect(
      const OrderChatMembers()(
        [9, 1],
        users,
        ownerAccount: null,
        adminIds: const [],
      ),
      [9, 1],
    );
  });
}
