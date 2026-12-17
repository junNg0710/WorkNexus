import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/domain/entities/provider_entity.dart';
import 'package:work_nexus/core/domain/entities/ticket.dart';
import 'package:work_nexus/core/domain/value_objects/priority.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/domain/value_objects/unified_status.dart';
import 'package:work_nexus/features/chat/domain/usecases/find_ticket_due.dart';

Ticket _ticket(TicketProviderEntity entity) => Ticket(
  id: 'acc:1',
  accountId: 'acc',
  projectId: 'acc:p',
  providerType: ProviderType.zentao,
  externalKey: '1',
  title: 't',
  body: '',
  priority: Priority.medium,
  status: UnifiedStatus.todo,
  providerStatus: 'wait',
  sourceHash: '',
  providerEntity: entity,
);

void main() {
  // Late in the day: what counts is the day, not 24 hours.
  final now = DateTime(2026, 12, 16, 23, 30);
  int? daysTo(String? deadline) => const FindTicketDue()(
    _ticket(TicketProviderEntity.zentaoTask(deadline: deadline)),
    now: now,
  )?.days;

  test('counts whole days from today', () {
    expect(daysTo('2026-12-16'), 0);
    expect(daysTo('2026-12-17'), 1);
    expect(daysTo('2026-12-14'), -2);
    expect(daysTo('2027-01-01'), 16);
  });

  test('a bug can be due too', () {
    final bug = _ticket(
      const TicketProviderEntity.zentaoBug(deadline: '2026-12-18'),
    );
    expect(const FindTicketDue()(bug, now: now)?.days, 2);
  });

  test('no deadline, or something that is not a date: none', () {
    expect(daysTo(null), isNull);
    expect(daysTo(''), isNull);
    expect(daysTo('soon'), isNull);
    expect(
      const FindTicketDue()(
        _ticket(const TicketProviderEntity.gitlabItem()),
        now: now,
      ),
      isNull,
    );
  });
}
