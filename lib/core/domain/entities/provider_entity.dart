import 'package:freezed_annotation/freezed_annotation.dart';

import '../value_objects/unified_status.dart';

part 'provider_entity.freezed.dart';
part 'provider_entity.g.dart';

@freezed
sealed class TicketProviderEntity with _$TicketProviderEntity {
  const factory TicketProviderEntity.zentaoBug({
    String? product,
    String? project,
    String? execution,
    String? branch,
    String? module,
    String? story,
    String? task,
    String? plan,
    String? productName,
    String? projectName,
    String? executionName,
    String? storyTitle,
    String? taskName,
    String? planName,
    String? bugType,
    String? os,
    String? browser,
    int? confirmed,
    int? severity,
    int? activatedCount,
    String? resolution,
    // `openedBy`/`resolvedBy` are display names (realname); the `*Handle`
    // variants are the stable login handles used by the "my tickets" filter so
    // a bug I opened or resolved still counts as mine even after ZenTao
    // reassigns it to the reporter for verification. See `FilterTickets`.
    String? openedBy,
    String? openedByHandle,
    DateTime? openedDate,
    String? openedBuild,
    String? assignedTo,
    DateTime? assignedDate,
    String? deadline,
    String? resolvedBy,
    String? resolvedByHandle,
    DateTime? resolvedDate,
    String? resolvedBuild,
    String? closedBy,
    DateTime? closedDate,
    String? lastEditedBy,
    DateTime? lastEditedDate,
    @Default(<TicketAttachment>[]) List<TicketAttachment> attachments,
  }) = ZenTaoBugEntity;

  /// Structured metadata for a ZenTao task: its parent, when it is a subtask,
  /// and its subtasks, when it is a parent.
  const factory TicketProviderEntity.zentaoTask({
    String? parentId,
    String? parentName,
    @Default(<TicketSubtask>[]) List<TicketSubtask> subtasks,
    // The execution (sprint) the task is in, where its subtasks and bugs go,
    // and the project that holds that execution.
    String? execution,
    String? project,
    // The product module the task sits in (id; '0' for none), as ZenTao's
    // task list groups by.
    String? module,
    // A parent task's status follows its subtasks, so ZenTao offers it fewer
    // actions (no start, finish or reopen).
    @Default(false) bool isParent,
    // Effort in hours: estimated, logged so far, and left.
    double? estimate,
    double? consumed,
    double? left,
    DateTime? realStarted,
    // Who created the task (login handle): ZenTao hands a finished task back
    // to them, so its finish form offers them first.
    String? openedByHandle,
    // What ZenTao's task view shows beside it: its kind, where it sits, what
    // it came from, its planned dates, and how it moved (names, not handles).
    String? taskType,
    String? executionName,
    String? story,
    String? storyTitle,
    String? fromBug,
    String? estStarted,
    String? deadline,
    String? openedBy,
    DateTime? openedDate,
    String? finishedBy,
    // Who finished it (login handle), for "related to me" (see
    // `IsRelatedToMe`); [finishedBy] is the name shown.
    String? finishedByHandle,
    DateTime? finishedDate,
    String? closedBy,
    DateTime? closedDate,
    DateTime? lastEditedDate,
  }) = ZenTaoTaskEntity;

  /// Structured metadata for a GitLab issue or merge request. MR-only fields
  /// (branches, merge status, draft, reviewers) are null on issues.
  const factory TicketProviderEntity.gitlabItem({
    String? projectPath,
    int? projectId,
    String? author,
    String? authorAvatarUrl,
    String? sourceBranch,
    String? targetBranch,
    String? mergeStatus,
    int? commitsBehind,
    bool? draft,
    int? upvotes,
    // Size of an MR's change (from its diffs), for compact summaries.
    int? additions,
    int? deletions,
    int? changedFiles,
    int? milestoneId,
    String? milestoneTitle,
    String? humanTimeEstimate,
    String? humanTotalTimeSpent,
    // Who closed it out and how (merged / closed MRs).
    String? mergedBy,
    DateTime? mergedAt,
    String? closedBy,
    DateTime? closedAt,
    String? mergeCommitSha,
    String? squashCommitSha,
    // The MR's merge options: squash commits, delete the source branch.
    bool? squash,
    bool? removeSourceBranch,
    // Approvals; null counts / flags when the instance didn't report them.
    @Default(<String>[]) List<String> approvedBy,
    int? approvalsRequired,
    int? approvalsLeft,
    bool? userHasApproved,
    bool? userCanApprove,
    @Default(<String>[]) List<String> reviewers,
    @Default(<String>[]) List<String> assignees,
    // The assignees' usernames: [assignees] are display names, and an
    // account knows its user by username.
    @Default(<String>[]) List<String> assigneeLogins,
    // The reviewers' usernames, likewise ([reviewers] are display names).
    // Empty in items stored before they were kept.
    @Default(<String>[]) List<String> reviewerLogins,
    @Default(<String, String>{}) Map<String, String> userAvatarUrls,
    // Provider label colors (label name → `#RRGGBB`) so chips match GitLab's
    // configured palette; empty when the fetch didn't request label details.
    @Default(<String, String>{}) Map<String, String> labelColors,
    @Default(<String, String>{}) Map<String, String> labelTextColors,
  }) = GitLabItemEntity;

  /// Structured metadata for a GitHub issue or pull request. PR-only fields
  /// (branches, merge state, draft, merged, reviewers) are null on issues.
  /// [repo] is the `owner/name` slug.
  const factory TicketProviderEntity.githubItem({
    String? repo,
    String? author,
    String? authorAvatarUrl,
    String? headBranch,
    String? baseBranch,
    String? mergeableState,
    bool? draft,
    bool? merged,
    int? comments,
    // Size of a PR's change, for compact summaries.
    int? additions,
    int? deletions,
    int? changedFiles,
    @Default(<String>[]) List<String> reviewers,
    @Default(<String>[]) List<String> assignees,
    // The assignees' logins: [assignees] are display names, and an account
    // knows its user by login.
    @Default(<String>[]) List<String> assigneeLogins,
    // The requested reviewers' logins, likewise ([reviewers] are names).
    // Empty in items stored before they were kept.
    @Default(<String>[]) List<String> reviewerLogins,
  }) = GitHubItemEntity;

  factory TicketProviderEntity.fromJson(Map<String, dynamic> json) =>
      _$TicketProviderEntityFromJson(json);
}

/// One subtask of a parent task (any level below it), as listed on the parent.
@freezed
abstract class TicketSubtask with _$TicketSubtask {
  const factory TicketSubtask({
    required String id,
    required String title,
    required UnifiedStatus status,
    int? priority,
    String? assignee,
    // The subtask's own parent: ZenTao lists every descendant of a task
    // flat, so this is what nests a grandchild under its parent. Null in
    // items stored before it was kept (they render as direct subtasks).
    String? parentId,
  }) = _TicketSubtask;

  factory TicketSubtask.fromJson(Map<String, dynamic> json) =>
      _$TicketSubtaskFromJson(json);
}

/// A file attached to a provider ticket (screenshot, screen recording, log).
///
/// [url] is the provider's authenticated download URL — the bytes are fetched
/// through the account's credentialed client, never opened directly. [size] is
/// in bytes; [extension] is the lowercased file extension without the dot.
@freezed
abstract class TicketAttachment with _$TicketAttachment {
  const factory TicketAttachment({
    required String id,
    required String title,
    required String url,
    String? extension,
    int? size,
    String? addedBy,
    DateTime? addedDate,

    /// Where a player can stream the file from, when the provider serves it
    /// with byte ranges (ZenTao's static upload path, which its web viewer
    /// plays; [url] goes through a download script that ignores ranges).
    String? streamUrl,
  }) = _TicketAttachment;

  factory TicketAttachment.fromJson(Map<String, dynamic> json) =>
      _$TicketAttachmentFromJson(json);
}
