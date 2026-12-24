import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/domain/entities/provider_entity.dart';
import 'package:work_nexus/core/domain/entities/ticket.dart';
import 'package:work_nexus/core/domain/value_objects/priority.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/domain/value_objects/unified_status.dart';
import 'package:work_nexus/features/chat/domain/usecases/find_ticket_person.dart';
import 'package:work_nexus/features/chat/domain/value_objects/ticket_person.dart';

Ticket _ticket({
  ProviderType provider = ProviderType.zentao,
  String? type,
  String status = 'active',
  UnifiedStatus unified = UnifiedStatus.todo,
  String? assignee,
  String? url,
  String key = '1',
  TicketProviderEntity? entity,
}) => Ticket(
  id: 'acc:$key',
  accountId: 'acc',
  projectId: 'acc:p',
  providerType: provider,
  externalKey: key,
  externalType: type,
  title: 't',
  body: '',
  priority: Priority.medium,
  status: unified,
  providerStatus: status,
  sourceHash: '',
  assignee: assignee,
  url: url,
  providerEntity: entity,
);

void main() {
  const find = FindTicketPerson();

  test(
    'a ZenTao ticket names its assignee, and says when that is the user',
    () {
      final ticket = _ticket(type: 'Bug', assignee: 'Minh');
      expect(find(ticket, me: 'minh'), (
        name: 'Minh',
        isMe: true,
        opened: false,
      ));
      expect(find(ticket, me: 'an')?.isMe, isFalse);
      expect(find(ticket)?.isMe, isFalse);
    },
  );

  test('an issue names whoever it is assigned to, else its author', () {
    TicketPerson? who(TicketProviderEntity entity, {String? me}) => find(
      _ticket(provider: ProviderType.gitlab, type: 'Issue', entity: entity),
      me: me,
    );
    const assigned = TicketProviderEntity.gitlabItem(
      author: 'Lan',
      assignees: ['Quốc Bảo'],
      assigneeLogins: ['bao'],
    );
    expect(who(assigned), (name: 'Quốc Bảo', isMe: false, opened: false));
    expect(who(assigned, me: 'Bao')?.isMe, isTrue, reason: 'by login');
    const shared = TicketProviderEntity.githubItem(
      author: 'Lan',
      assignees: ['Quốc Bảo', 'An'],
      assigneeLogins: ['bao', 'an'],
    );
    expect(who(shared, me: 'bao'), (
      name: 'Quốc Bảo, An',
      isMe: false,
      opened: false,
    ));
    expect(who(const TicketProviderEntity.gitlabItem(author: 'Lan')), (
      name: 'Lan',
      isMe: false,
      opened: true,
    ));
  });

  test('a merge request names its author', () {
    final person = find(
      _ticket(
        provider: ProviderType.gitlab,
        assignee: 'someone',
        entity: const TicketProviderEntity.gitlabItem(author: 'Bảo'),
      ),
    );
    expect(person, (name: 'Bảo', isMe: false, opened: true));
  });

  test("nobody, or ZenTao's made-up closed user: no name", () {
    expect(find(_ticket(type: 'Bug')), isNull);
    expect(find(_ticket(type: 'Bug', assignee: ' ')), isNull);
    expect(find(_ticket(type: 'Bug', assignee: 'closed')), isNull);
  });

  test('hours left show only while a task is not finished', () {
    Ticket task(String status, double? left) => _ticket(
      type: 'Task',
      status: status,
      entity: TicketProviderEntity.zentaoTask(left: left),
    );
    expect(FindTicketPerson.hoursLeft(task('doing', 2)), 2);
    expect(FindTicketPerson.hoursLeft(task('done', 2)), isNull);
    expect(FindTicketPerson.hoursLeft(task('doing', 0)), isNull);
    expect(FindTicketPerson.hoursLeft(task('doing', null)), isNull);
  });
}
