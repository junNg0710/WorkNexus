import 'dart:math' as math;

import '../../../../core/domain/entities/provider_entity.dart';
import '../../../../core/domain/entities/ticket.dart';

/// What holds an open merge request back, said before its approvals.
enum MergeRequestFlag { conflicts, draft }

/// Approvals a merge request has: [given] of [required] when the instance
/// asks for some (null when it asks for none or did not say); [done] once
/// none are left.
typedef MergeRequestApprovals = ({int given, int? required, bool done});

/// The branch a merge or pull request goes from and into, how big its change
/// is and whether it can go in: each part null when its provider did not say.
typedef MergeRequestChange = ({
  String? source,
  String? target,
  int? files,
  int? additions,
  int? deletions,
  MergeRequestFlag? flag,
  MergeRequestApprovals? approvals,
});

/// Reads [MergeRequestChange] from what a GitLab merge request or a GitHub
/// pull request already holds; null for any other ticket.
class DescribeMergeRequestChange {
  const DescribeMergeRequestChange();

  /// The cells of the bar that splits lines added from lines removed.
  static const cells = 5;

  // GitLab's `detailed_merge_status` for conflicts, and what its older
  // `merge_status` said instead.
  static const _gitLabConflicts = {
    'conflict',
    'broken_status',
    'cannot_be_merged',
  };

  MergeRequestChange? call(Ticket ticket) {
    final status = ticket.providerStatus.toLowerCase();
    final open = status != 'merged' && status != 'closed';
    return switch (ticket.providerEntity) {
      GitLabItemEntity(:final draft, :final mergeStatus) && final e => (
        source: e.sourceBranch,
        target: e.targetBranch,
        files: e.changedFiles,
        additions: e.additions,
        deletions: e.deletions,
        flag: !open
            ? null
            : _gitLabConflicts.contains(mergeStatus)
            ? MergeRequestFlag.conflicts
            : (draft ?? false) || status == 'draft'
            ? MergeRequestFlag.draft
            : null,
        approvals: _approvals(e),
      ),
      GitHubItemEntity(:final draft, :final mergeableState, :final merged) &&
          final e =>
        (
          source: e.headBranch,
          target: e.baseBranch,
          files: e.changedFiles,
          additions: e.additions,
          deletions: e.deletions,
          flag: !open || (merged ?? false)
              ? null
              // GitHub's word for a pull request with conflicts.
              : mergeableState == 'dirty'
              ? MergeRequestFlag.conflicts
              : (draft ?? false) || status == 'draft'
              ? MergeRequestFlag.draft
              : null,
          // GitHub's pulls API keeps no count of approvals.
          approvals: null,
        ),
      _ => null,
    };
  }

  /// How many of the [cells] stand for lines added; null when the count of
  /// either is not known or there are none to split.
  static int? addedCells(int? additions, int? deletions) {
    if (additions == null || deletions == null) return null;
    final total = additions + deletions;
    if (total <= 0) return null;
    return (cells * additions / total).round();
  }

  /// GitLab's approvals. An instance without approval rules reports none
  /// required, which says nothing: then only approvals given are shown.
  static MergeRequestApprovals? _approvals(GitLabItemEntity e) {
    final given = e.approvedBy.length;
    final required = e.approvalsRequired;
    if (required == null || required <= 0) {
      return given > 0 ? (given: given, required: null, done: true) : null;
    }
    final left = e.approvalsLeft ?? math.max(0, required - given);
    return (
      // Code owners' approvals can count without being listed one by one.
      given: math.max(given, required - left),
      required: required,
      done: left <= 0,
    );
  }
}
