import '../../../../core/domain/adapters/ticket_detail_service.dart';
import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/error/result.dart';
import 'pick_zentao_assignable.dart';

/// What a bulk assign did with each picked ticket.
typedef ZenTaoBulkAssignReport = ({
  List<Ticket> assigned,
  List<({Ticket ticket, Failure failure})> failed,
  List<Ticket> skipped,
});

/// Assigns several ZenTao bugs and tasks to one person, with the same note.
///
/// One ticket at a time through the single assign (ZenTao's classic action,
/// which keeps each task's own hours left), carrying on past a refusal so one
/// bad ticket never stops the rest. Tickets ZenTao would refuse outright are
/// skipped (see [PickZenTaoAssignable]).
class AssignZenTaoTickets {
  const AssignZenTaoTickets(this._service);

  final TicketDetailService _service;

  Future<ZenTaoBulkAssignReport> call(
    List<Ticket> tickets, {
    required String assignee,
    String? comment,
    void Function(int done, int total)? onProgress,
  }) async {
    final pick = const PickZenTaoAssignable()(tickets);
    final assigned = <Ticket>[];
    final failed = <({Ticket ticket, Failure failure})>[];
    final total = pick.assignable.length;
    for (final ticket in pick.assignable) {
      onProgress?.call(assigned.length + failed.length, total);
      final res = await _service.assignTicket(
        ticket,
        assignee: assignee,
        comment: comment,
      );
      switch (res) {
        case Ok():
          assigned.add(ticket);
        case Err(:final failure):
          failed.add((ticket: ticket, failure: failure));
      }
    }
    onProgress?.call(total, total);
    return (assigned: assigned, failed: failed, skipped: pick.skipped);
  }
}
