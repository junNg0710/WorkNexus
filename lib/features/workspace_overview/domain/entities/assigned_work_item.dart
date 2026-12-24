import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../../core/domain/value_objects/priority.dart';
import '../../../../core/domain/value_objects/provider_type.dart';
import '../../../../core/domain/value_objects/unified_status.dart';

part 'assigned_work_item.freezed.dart';

enum AssignedReason { assignee, reviewer }

@freezed
abstract class AssignedWorkItem with _$AssignedWorkItem {
  const factory AssignedWorkItem({
    required String ticketId,
    required ProviderType provider,

    /// What the provider calls the item (`Bug`, `Task`, `MergeRequest`…).
    String? externalType,
    required String displayKey,
    required String title,
    required UnifiedStatus status,

    /// The provider's raw status code (`active`, `wait`, `opened`…).
    required String statusLabel,
    required AssignedReason reason,

    /// Null when the provider has none: GitLab and GitHub only know a
    /// priority from a label.
    Priority? priority,

    /// Who wrote the PR/MR, and the size of its change.
    String? author,
    int? additions,
    int? deletions,
    DateTime? due,
    DateTime? updatedAt,
  }) = _AssignedWorkItem;
}
