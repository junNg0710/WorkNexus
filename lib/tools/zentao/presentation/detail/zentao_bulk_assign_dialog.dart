import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/di/providers.dart';
import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_snack.dart';
import '../../../../core/widgets/inline_status.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/detail/presentation/widgets/action_dialog_scaffold.dart';
import '../../../../shared/detail/presentation/widgets/ticket_note_field.dart';
import '../../domain/usecases/assign_zentao_tickets.dart';
import '../../domain/usecases/pick_zentao_assignable.dart';
import '../providers/zentao_selection_providers.dart';

/// Assigns the bugs or tasks ticked in a ZenTao list to one person, with one
/// note. Tickets ZenTao would refuse are named up front and left out; the ones
/// that fail stay ticked, to be tried again.
class ZenTaoBulkAssignDialog extends ConsumerStatefulWidget {
  const ZenTaoBulkAssignDialog({
    super.key,
    required this.tickets,
    required this.bugs,
  });

  /// Not empty: the list offers the dialog only once a row is ticked.
  final List<Ticket> tickets;
  final bool bugs;

  @override
  ConsumerState<ZenTaoBulkAssignDialog> createState() =>
      _ZenTaoBulkAssignDialogState();
}

class _ZenTaoBulkAssignDialogState
    extends ConsumerState<ZenTaoBulkAssignDialog> {
  late final _pick = const PickZenTaoAssignable()(widget.tickets);
  // Same account for every ticket: its note uploads and user list serve all.
  late final _lead = widget.tickets.first;
  late final _note = TicketNoteController(_lead);
  String? _assignee;
  ({int done, int total})? _progress;

  bool get _busy => _progress != null;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final assignee = _assignee;
    if (assignee == null) return;
    final l = AppL10n.of(context);
    final navigator = Navigator.of(context);
    setState(() => _progress = (done: 0, total: _pick.assignable.length));
    final report =
        await AssignZenTaoTickets(ref.read(ticketDetailServiceProvider))(
          widget.tickets,
          assignee: assignee,
          comment: _note.value,
          onProgress: (done, total) {
            if (mounted) setState(() => _progress = (done: done, total: total));
          },
        );
    if (!mounted) return;
    ref
        .read(zentaoSelectionProvider(widget.bugs).notifier)
        .set(report.failed.map((f) => f.ticket.id));
    final ZenTaoBulkAssignReport(:assigned, :failed) = report;
    showAppSnack(
      context,
      [
        if (assigned.isNotEmpty)
          l.zentaoBulkAssigned(assigned.length, assignee),
        if (failed.isNotEmpty)
          l.zentaoBulkAssignFailed(
            failed.length,
            failed.map((f) => '#${f.ticket.externalKey}').join(', '),
          ),
      ].join(' · '),
      kind: failed.isEmpty
          ? AppToastKind.success
          : assigned.isEmpty
          ? AppToastKind.error
          : AppToastKind.warning,
    );
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppL10n.of(context);
    final s = context.spacing;
    final progress = _progress;
    final skipped = _pick.skipped.length;
    final hasTask = _pick.assignable.any(
      (t) => (t.externalType ?? '').toLowerCase() == 'task',
    );
    return PopScope(
      // A run under way finishes and reports before the dialog closes.
      canPop: !_busy,
      child: ActionScaffold(
        title: l.zentaoBulkAssignTitle(_pick.assignable.length),
        submitLabel: l.assign,
        icon: LucideIcons.userPlus300,
        busy: _busy,
        canSubmit: _assignee != null && _pick.assignable.isNotEmpty,
        onSubmit: _submit,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FieldLabel(l.fieldAssignTo),
            AssigneeDropdown(
              ticketId: _lead.id,
              value: _assignee,
              onChanged: (v) => setState(() => _assignee = v),
            ),
            SizedBox(height: s.xl2),
            FieldLabel(l.zentaoNote),
            TicketNoteField(ticket: _lead, controller: _note),
            if (hasTask || skipped > 0) SizedBox(height: s.md),
            if (hasTask) AppInlineNote(text: l.zentaoBulkAssignKeepsLeft),
            if (skipped > 0)
              AppInlineNote(
                text: l.zentaoBulkAssignSkipped(skipped),
                isError: _pick.assignable.isEmpty,
              ),
            if (progress != null) ...[
              SizedBox(height: s.md),
              AppInlineNote(
                text: l.zentaoBulkAssignProgress(progress.done, progress.total),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
