import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/domain/entities/provider_entity.dart';
import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/domain/usecases/describe_ticket_flow.dart';
import '../../../../core/settings/app_settings.dart';
import '../../../../core/theme/app_borders.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/detail/presentation/detail_providers.dart';
import '../../../../shared/detail/presentation/widgets/comment_composer.dart';
import '../../../../shared/detail/presentation/widgets/detail_body_card.dart';
import '../../../../shared/detail/presentation/widgets/detail_section_card.dart';
import '../../domain/usecases/list_zentao_create_actions.dart';
import '../../domain/usecases/sum_zentao_task_hours.dart';
import '../../domain/value_objects/zentao_create_action.dart';
import 'bug_attachments.dart';
import 'zentao_activity_card.dart';
import 'zentao_detail_heading.dart';
import 'zentao_detail_top_bar.dart';
import 'zentao_details_card.dart';
import 'zentao_hours_card.dart';
import 'zentao_related_bugs_card.dart';
import 'zentao_sticky_details_layout.dart';
import 'zentao_subtasks_card.dart';

/// Width of the Details column beside the other cards in two panes.
const double _kDetailsWidth = 310;

/// Narrower than this the two panes stack into one column.
const double _kTwoPaneMin = 680;

/// A ZenTao bug's or task's page: its head (title, people, status, actions)
/// over its sections as cards, Details beside them in two panes or first in
/// one, with the box to write a comment kept at the foot.
class ZenTaoDetail extends ConsumerWidget {
  const ZenTaoDetail({super.key, required this.ticket, this.onClose});

  final Ticket ticket;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final s = context.spacing;
    final l = AppL10n.of(context);
    final syncing = ref.watch(ticketDetailSyncProvider(ticket.id)).isLoading;
    final twoPane =
        ref.watch(appSettingsProvider.select((s) => s.detailLayout)) ==
        DetailLayout.twoPane;
    final entity = ticket.providerEntity;
    final task = entity is ZenTaoTaskEntity ? entity : null;
    final bug = entity is ZenTaoBugEntity ? entity : null;
    final open = const DescribeTicketFlow()(ticket)?.open ?? true;
    final hours = task == null
        ? null
        : const SumZenTaoTaskHours()(task, open: open);
    final subtasks =
        task != null &&
        (task.subtasks.isNotEmpty ||
            const ListZenTaoCreateActions()(
              ticket,
            ).contains(ZenTaoCreateAction.subtask));
    final cards = <Widget>[
      if (hours != null && hours.logged + hours.left > 0)
        ZenTaoHoursCard(hours: hours, open: open),
      DetailBodyCard(
        ticket: ticket,
        title: bug != null ? l.fieldSteps : l.description,
        empty: bug != null ? l.ticketNoSteps : l.ticketNoDescription,
      ),
      if (task != null && subtasks)
        ZenTaoSubtasksCard(ticket: ticket, task: task),
      if (task != null) ZenTaoRelatedBugsCard(ticket: ticket),
      if (bug != null && bug.attachments.isNotEmpty)
        DetailSectionCard(
          title: l.attachments,
          note: '${bug.attachments.length}',
          blocks: [
            Padding(
              padding: DetailSectionCard.inset(context),
              child: BugAttachments(
                ticket: ticket,
                attachments: bug.attachments,
                bare: true,
              ),
            ),
          ],
        ),
      ZenTaoActivityCard(ticket: ticket),
    ];
    final details = ZenTaoDetailsCard(ticket: ticket);
    return Material(
      color: c.background,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ZenTaoDetailTopBar(ticket: ticket, onClose: onClose),
          // A constant-height slot, so the bar coming and going never shifts
          // the page.
          SizedBox(
            height: context.borders.thick,
            child: syncing
                ? LinearProgressIndicator(
                    minHeight: context.borders.thick,
                    backgroundColor: Colors.transparent,
                  )
                : null,
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, viewport) => SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ZenTaoDetailHeading(ticket: ticket),
                    Padding(
                      padding: EdgeInsets.fromLTRB(s.xl3, s.xl3, s.xl3, s.xl5),
                      child: LayoutBuilder(
                        builder: (context, constraints) =>
                            twoPane && constraints.maxWidth >= _kTwoPaneMin
                            // Details stays in view while the ticket
                            // scrolls past it.
                            ? ZenTaoStickyDetailsLayout(
                                sideWidth: _kDetailsWidth,
                                gap: s.xl3,
                                viewportHeight: viewport.maxHeight,
                                stickTop: s.xl3,
                                stickBottom: s.xl5,
                                main: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  spacing: s.xl3,
                                  children: cards,
                                ),
                                side: ClipRRect(
                                  borderRadius: BorderRadius.circular(
                                    context.radii.lg,
                                  ),
                                  child: SingleChildScrollView(
                                    primary: false,
                                    child: details,
                                  ),
                                ),
                              )
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                spacing: s.xl3,
                                children: [details, ...cards],
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Material(
            color: c.card,
            shape: Border(top: context.hairlineSide),
            child: Padding(
              padding: EdgeInsets.fromLTRB(s.xl3, s.lg, s.xl3, s.xl),
              // Never a draft carried over to the next ticket shown here.
              child: CommentComposer(
                key: ValueKey(ticket.id),
                ticket: ticket,
                compact: true,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
