import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/di/providers.dart';
import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/detail/presentation/widgets/detail_section_card.dart';
import '../../domain/usecases/list_related_zentao_bugs.dart';
import '../../domain/value_objects/zentao_create_action.dart';
import 'zentao_action_items.dart';
import 'zentao_linked_ticket_row.dart';

/// The bugs reported against a task, from those this device has loaded, and
/// reporting another.
class ZenTaoRelatedBugsCard extends ConsumerWidget {
  const ZenTaoRelatedBugsCard({super.key, required this.ticket});

  final Ticket ticket;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppL10n.of(context);
    final bugs = const ListRelatedZenTaoBugs()(
      ticket,
      ref.watch(ticketsProvider).value ?? const [],
    );
    final report = zenTaoCreateItem(
      context,
      ref,
      ticket,
      ZenTaoCreateAction.bugFromTask,
    );
    return DetailSectionCard(
      title: l.ticketRelatedBugs,
      note: bugs.isEmpty ? l.ticketNoneYet : '${bugs.length}',
      trailing: [
        if (report != null)
          AppButton.text(
            size: AppButtonSize.small,
            icon: LucideIcons.plus300,
            onPressed: report.run,
            child: Text(report.look.label),
          ),
      ],
      blocks: [for (final bug in bugs) ZenTaoLinkedTicketRow(ticket: bug)],
    );
  }
}
