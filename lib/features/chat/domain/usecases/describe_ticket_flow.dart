import '../../../../core/domain/entities/provider_entity.dart';
import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/domain/value_objects/provider_type.dart';
import '../../../../core/domain/value_objects/unified_status.dart';
import '../value_objects/ticket_flow.dart';

/// Where a ticket linked in a chat is on its way: a ZenTao bug or task, a
/// GitLab merge request or a GitHub pull request. Null for anything without
/// such stages (a story, an issue) or in a state not known here.
class DescribeTicketFlow {
  const DescribeTicketFlow();

  static const _bug = [
    TicketStep.notConfirmed,
    TicketStep.confirmed,
    TicketStep.resolved,
    TicketStep.closed,
  ];

  TicketFlow? call(Ticket ticket) {
    final raw = ticket.providerStatus.trim().toLowerCase();
    return switch (ticket.providerType) {
      ProviderType.zentao => switch (ticket.externalType?.toLowerCase()) {
        'bug' => _bugFlow(ticket, raw),
        'task' => _taskFlow(raw),
        _ => null,
      },
      ProviderType.gitlab ||
      ProviderType.github => _mergeRequestFlow(ticket, raw),
      _ => null,
    };
  }

  static TicketFlow? _bugFlow(Ticket ticket, String raw) => switch (raw) {
    // ZenTao keeps a bug nobody confirmed "active" too: it is in the inbox.
    'active' when ticket.status == UnifiedStatus.inbox => (
      steps: _bug,
      current: 0,
      tone: TicketTone.fresh,
      open: true,
    ),
    'active' => (steps: _bug, current: 1, tone: TicketTone.active, open: true),
    'resolved' => (
      steps: _bug,
      current: 2,
      tone: _fixed(ticket) ? TicketTone.settled : TicketTone.paused,
      open: false,
    ),
    'closed' => (steps: _bug, current: 3, tone: TicketTone.quiet, open: false),
    _ => null,
  };

  /// Whether a resolved bug was fixed, as far as it says, rather than put down
  /// as a duplicate, by design and so on.
  static bool _fixed(Ticket ticket) => switch (ticket.providerEntity) {
    ZenTaoBugEntity(:final resolution?) when resolution.trim().isNotEmpty =>
      resolution.trim().toLowerCase() == 'fixed',
    _ => true,
  };

  static TicketFlow? _taskFlow(String raw) {
    List<TicketStep> steps({
      TicketStep doing = TicketStep.doing,
      TicketStep last = TicketStep.closed,
    }) => [TicketStep.notStarted, doing, TicketStep.done, last];
    return switch (raw) {
      'wait' => (
        steps: steps(),
        current: 0,
        tone: TicketTone.quiet,
        open: true,
      ),
      'doing' => (
        steps: steps(),
        current: 1,
        tone: TicketTone.active,
        open: true,
      ),
      'pause' => (
        steps: steps(doing: TicketStep.paused),
        current: 1,
        tone: TicketTone.paused,
        open: true,
      ),
      'done' => (
        steps: steps(),
        current: 2,
        tone: TicketTone.settled,
        open: false,
      ),
      'closed' => (
        steps: steps(),
        current: 3,
        tone: TicketTone.quiet,
        open: false,
      ),
      'cancel' => (
        steps: steps(last: TicketStep.canceled),
        current: 3,
        tone: TicketTone.quiet,
        open: false,
      ),
      _ => null,
    };
  }

  static TicketFlow? _mergeRequestFlow(Ticket ticket, String raw) {
    final isMergeRequest = switch (ticket.providerEntity) {
      GitLabItemEntity(:final sourceBranch) => sourceBranch != null,
      GitHubItemEntity(:final headBranch) => headBranch != null,
      _ => false,
    };
    if (!isMergeRequest) return null;
    const steps = [TicketStep.inReview, TicketStep.approved, TicketStep.merged];
    return switch (raw) {
      'merged' => (
        steps: steps,
        current: 2,
        tone: TicketTone.quiet,
        open: false,
      ),
      'closed' => (
        steps: const [TicketStep.inReview, TicketStep.closed],
        current: 1,
        tone: TicketTone.quiet,
        open: false,
      ),
      _ when _approved(ticket) => (
        steps: steps,
        current: 1,
        tone: TicketTone.settled,
        open: true,
      ),
      _ => (steps: steps, current: 0, tone: TicketTone.active, open: true),
    };
  }

  /// Someone approved it and no further approval is asked for.
  static bool _approved(Ticket ticket) => switch (ticket.providerEntity) {
    GitLabItemEntity(:final approvedBy, :final approvalsLeft) =>
      approvedBy.isNotEmpty && (approvalsLeft ?? 0) == 0,
    _ => false,
  };
}
