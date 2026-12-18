import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/domain/entities/provider_entity.dart';
import 'package:work_nexus/core/domain/entities/ticket.dart';
import 'package:work_nexus/core/domain/value_objects/priority.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/domain/value_objects/unified_status.dart';
import 'package:work_nexus/features/chat/domain/usecases/describe_merge_request_change.dart';

Ticket _mr(TicketProviderEntity entity, {String status = 'opened'}) => Ticket(
  id: 'gl:mr:1',
  accountId: 'gl',
  projectId: 'gl:sample/app',
  providerType: ProviderType.gitlab,
  externalKey: '1',
  title: 'Sample change',
  body: '',
  priority: Priority.medium,
  status: UnifiedStatus.todo,
  providerStatus: status,
  sourceHash: '',
  providerEntity: entity,
);

void main() {
  const describe = DescribeMergeRequestChange();

  test('reads branches and size from a GitLab merge request', () {
    final change = describe(
      _mr(
        const TicketProviderEntity.gitlabItem(
          sourceBranch: 'fix/viewer',
          targetBranch: 'develop',
          changedFiles: 4,
          additions: 128,
          deletions: 37,
        ),
      ),
    );
    expect(change?.source, 'fix/viewer');
    expect(change?.target, 'develop');
    expect(change?.files, 4);
    expect(change?.additions, 128);
    expect(change?.deletions, 37);
    expect(change?.flag, isNull);
    expect(change?.approvals, isNull);
  });

  test('reads head and base from a GitHub pull request', () {
    final change = describe(
      _mr(
        const TicketProviderEntity.githubItem(
          headBranch: 'feature/a',
          baseBranch: 'main',
          changedFiles: 1,
        ),
        status: 'open',
      ),
    );
    expect(change?.source, 'feature/a');
    expect(change?.target, 'main');
    expect(change?.approvals, isNull);
  });

  test('is null for a ZenTao ticket', () {
    expect(describe(_mr(const TicketProviderEntity.zentaoBug())), isNull);
  });

  group('the bar of lines added and removed', () {
    test('splits five cells by share', () {
      expect(DescribeMergeRequestChange.addedCells(128, 37), 4);
      expect(DescribeMergeRequestChange.addedCells(10, 10), 3);
      expect(DescribeMergeRequestChange.addedCells(0, 12), 0);
      expect(DescribeMergeRequestChange.addedCells(12, 0), 5);
    });

    test('is not drawn without both counts or with nothing changed', () {
      expect(DescribeMergeRequestChange.addedCells(null, 3), isNull);
      expect(DescribeMergeRequestChange.addedCells(3, null), isNull);
      expect(DescribeMergeRequestChange.addedCells(0, 0), isNull);
    });
  });

  group('flag', () {
    MergeRequestFlag? flagOf(TicketProviderEntity e, {String s = 'opened'}) =>
        describe(_mr(e, status: s))?.flag;

    test('conflicts, by any of GitLab and GitHub words for them', () {
      for (final status in ['conflict', 'broken_status', 'cannot_be_merged']) {
        expect(
          flagOf(TicketProviderEntity.gitlabItem(mergeStatus: status)),
          MergeRequestFlag.conflicts,
          reason: status,
        );
      }
      expect(
        flagOf(
          const TicketProviderEntity.githubItem(mergeableState: 'dirty'),
          s: 'open',
        ),
        MergeRequestFlag.conflicts,
      );
    });

    test('conflicts come before draft', () {
      expect(
        flagOf(
          const TicketProviderEntity.gitlabItem(
            mergeStatus: 'conflict',
            draft: true,
          ),
        ),
        MergeRequestFlag.conflicts,
      );
    });

    test('draft, by the flag or the status', () {
      expect(
        flagOf(const TicketProviderEntity.gitlabItem(draft: true)),
        MergeRequestFlag.draft,
      );
      expect(
        flagOf(const TicketProviderEntity.githubItem(), s: 'draft'),
        MergeRequestFlag.draft,
      );
    });

    test('none once merged or closed, nor for a mergeable one', () {
      const conflicted = TicketProviderEntity.gitlabItem(
        mergeStatus: 'conflict',
      );
      expect(flagOf(conflicted, s: 'merged'), isNull);
      expect(flagOf(conflicted, s: 'closed'), isNull);
      expect(
        flagOf(const TicketProviderEntity.gitlabItem(mergeStatus: 'mergeable')),
        isNull,
      );
      expect(
        flagOf(
          const TicketProviderEntity.githubItem(
            mergeableState: 'dirty',
            merged: true,
          ),
          s: 'open',
        ),
        isNull,
      );
    });
  });

  group('approvals', () {
    MergeRequestApprovals? of(TicketProviderEntity e) =>
        describe(_mr(e))?.approvals;

    test('some left', () {
      expect(
        of(
          const TicketProviderEntity.gitlabItem(
            approvedBy: ['a'],
            approvalsRequired: 2,
            approvalsLeft: 1,
          ),
        ),
        (given: 1, required: 2, done: false),
      );
    });

    test('none left', () {
      expect(
        of(
          const TicketProviderEntity.gitlabItem(
            approvedBy: ['a', 'b'],
            approvalsRequired: 2,
            approvalsLeft: 0,
          ),
        ),
        (given: 2, required: 2, done: true),
      );
      expect(
        of(
          const TicketProviderEntity.gitlabItem(
            approvedBy: ['a'],
            approvalsRequired: 1,
            approvalsLeft: 0,
          ),
        ),
        (given: 1, required: 1, done: true),
      );
    });

    test('approvals counted without being listed still count', () {
      expect(
        of(
          const TicketProviderEntity.gitlabItem(
            approvalsRequired: 2,
            approvalsLeft: 0,
          ),
        ),
        (given: 2, required: 2, done: true),
      );
    });

    test('works out what is left when the instance did not say', () {
      expect(
        of(
          const TicketProviderEntity.gitlabItem(
            approvedBy: ['a'],
            approvalsRequired: 2,
          ),
        ),
        (given: 1, required: 2, done: false),
      );
    });

    test('without a required count only approvals given show', () {
      expect(of(const TicketProviderEntity.gitlabItem()), isNull);
      expect(
        of(const TicketProviderEntity.gitlabItem(approvalsRequired: 0)),
        isNull,
      );
      expect(
        of(
          const TicketProviderEntity.gitlabItem(
            approvedBy: ['a', 'b'],
            approvalsRequired: 0,
          ),
        ),
        (given: 2, required: null, done: true),
      );
    });
  });
}
