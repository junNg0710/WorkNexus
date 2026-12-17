import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/domain/entities/provider_entity.dart';
import 'package:work_nexus/core/domain/entities/ticket.dart';
import 'package:work_nexus/core/domain/value_objects/priority.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/domain/value_objects/unified_status.dart';
import 'package:work_nexus/features/chat/domain/usecases/describe_ticket_flow.dart';
import 'package:work_nexus/features/chat/domain/value_objects/ticket_flow.dart';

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
  const describe = DescribeTicketFlow();
  TicketStep? stepOf(Ticket ticket) => switch (describe(ticket)) {
    (:final steps, :final current, tone: _, open: _) => steps[current],
    null => null,
  };

  test('a bug: not confirmed, confirmed, resolved, closed', () {
    expect(
      stepOf(_ticket(type: 'Bug', unified: UnifiedStatus.inbox)),
      TicketStep.notConfirmed,
    );
    expect(stepOf(_ticket(type: 'Bug')), TicketStep.confirmed);
    expect(
      stepOf(_ticket(type: 'Bug', status: 'resolved')),
      TicketStep.resolved,
    );
    expect(stepOf(_ticket(type: 'Bug', status: 'closed')), TicketStep.closed);
  });

  test('a bug resolved without a fix does not read as done well', () {
    TicketTone? tone(String? resolution) => describe(
      _ticket(
        type: 'Bug',
        status: 'resolved',
        entity: TicketProviderEntity.zentaoBug(resolution: resolution),
      ),
    )?.tone;
    expect(tone('fixed'), TicketTone.settled);
    expect(tone(null), TicketTone.settled);
    expect(tone('duplicate'), TicketTone.paused);
  });

  test('a task stands at its status, paused and canceled included', () {
    const expected = {
      'wait': (TicketStep.notStarted, true),
      'doing': (TicketStep.doing, true),
      'pause': (TicketStep.paused, true),
      'done': (TicketStep.done, false),
      'closed': (TicketStep.closed, false),
      'cancel': (TicketStep.canceled, false),
    };
    for (final MapEntry(key: status, value: (step, open)) in expected.entries) {
      final ticket = _ticket(type: 'Task', status: status);
      expect(stepOf(ticket), step, reason: status);
      expect(describe(ticket)?.open, open, reason: status);
    }
  });

  test('a merge request is approved once no approval is missing', () {
    Ticket mr(String status, {List<String> by = const [], int? left}) =>
        _ticket(
          provider: ProviderType.gitlab,
          type: 'MergeRequest',
          status: status,
          entity: TicketProviderEntity.gitlabItem(
            sourceBranch: 'fix',
            approvedBy: by,
            approvalsLeft: left,
          ),
        );
    expect(stepOf(mr('opened')), TicketStep.inReview);
    expect(stepOf(mr('opened', by: ['An'], left: 1)), TicketStep.inReview);
    expect(stepOf(mr('opened', by: ['An'], left: 0)), TicketStep.approved);
    expect(stepOf(mr('merged')), TicketStep.merged);
    expect(stepOf(mr('closed')), TicketStep.closed);
  });

  test('a story, an issue or an unknown state has no stages', () {
    expect(describe(_ticket(type: 'Story')), isNull);
    expect(describe(_ticket(type: 'Bug', status: 'odd')), isNull);
    expect(
      describe(
        _ticket(
          provider: ProviderType.gitlab,
          type: 'Issue',
          status: 'opened',
          entity: const TicketProviderEntity.gitlabItem(),
        ),
      ),
      isNull,
    );
  });
}
