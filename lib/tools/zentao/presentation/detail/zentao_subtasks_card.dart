import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/domain/entities/provider_entity.dart';
import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/domain/value_objects/unified_status.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/detail/presentation/widgets/detail_section_card.dart';
import '../../domain/value_objects/zentao_create_action.dart';
import 'subtask_list.dart';
import 'zentao_action_items.dart';

/// A task's subtasks as a card: how many are done, the rows, and adding one
/// where ZenTao allows it.
class ZenTaoSubtasksCard extends ConsumerWidget {
  const ZenTaoSubtasksCard({
    super.key,
    required this.ticket,
    required this.task,
  });

  final Ticket ticket;
  final ZenTaoTaskEntity task;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppL10n.of(context);
    final subtasks = task.subtasks;
    final done = subtasks.where((t) => t.status == UnifiedStatus.done).length;
    final add = zenTaoCreateItem(
      context,
      ref,
      ticket,
      ZenTaoCreateAction.subtask,
    );
    return DetailSectionCard(
      title: l.subtasks,
      note: subtasks.isEmpty
          ? l.ticketNoneYet
          : l.ticketSubtasksDone(done, subtasks.length),
      trailing: [
        if (add != null)
          AppButton.text(
            size: AppButtonSize.small,
            icon: LucideIcons.plus300,
            onPressed: add.run,
            child: Text(add.look.label),
          ),
      ],
      blocks: [
        if (subtasks.isNotEmpty)
          SubtaskList(ticket: ticket, subtasks: subtasks, bare: true),
      ],
    );
  }
}
