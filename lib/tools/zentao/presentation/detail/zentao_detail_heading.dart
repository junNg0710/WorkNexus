import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/domain/entities/provider_entity.dart';
import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/domain/usecases/describe_ticket_flow.dart';
import '../../../../core/theme/app_borders.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/detail/presentation/widgets/detail_title_text.dart';
import '../widgets/zentao_formatters.dart';
import 'parent_task_link.dart';
import 'zentao_detail_actions.dart';
import 'zentao_detail_people.dart';
import 'zentao_status_track.dart';

/// The status track never grows wider than this: past it the bars read as
/// a line, not steps.
const double _kTrackMax = 440;

/// The head of a ZenTao bug's or task's page: its parent task, its title
/// (its bracketed tags greyed), its people, then where it is in its flow
/// beside what can be done next.
class ZenTaoDetailHeading extends StatelessWidget {
  const ZenTaoDetailHeading({super.key, required this.ticket});

  final Ticket ticket;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = context.spacing;
    final flow = const DescribeTicketFlow()(ticket);
    final parent = switch (ticket.providerEntity) {
      ZenTaoTaskEntity(:final parentId?, :final parentName) => ParentTaskLink(
        ticket: ticket,
        parentId: parentId,
        parentName: parentName,
      ),
      _ => null,
    };
    final title = context.typography.detailTitle;
    return Material(
      color: c.card,
      shape: Border(bottom: context.hairlineSide),
      child: Padding(
        padding: EdgeInsets.fromLTRB(s.xl4, s.xl3, s.xl4, s.xl3 + s.xxs),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (parent != null) ...[
              Align(alignment: Alignment.centerLeft, child: parent),
              SizedBox(height: s.sm),
            ],
            DetailTitleText(
              ticket: ticket,
              builder: (context, text) {
                final (name, tags) = ZenTaoFormatters.extractTags(text);
                return SelectableText.rich(
                  TextSpan(
                    children: [
                      if (tags.isNotEmpty)
                        TextSpan(
                          text: '${tags.map((t) => '[$t]').join()} ',
                          style: title.copyWith(
                            color: c.textSecondary,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                      TextSpan(text: name),
                    ],
                  ),
                  style: title.copyWith(color: c.textPrimary),
                );
              },
            ),
            SizedBox(height: s.lg),
            ZenTaoDetailPeople(ticket: ticket),
            SizedBox(height: s.xl),
            LayoutBuilder(
              builder: (context, constraints) => Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: s.xl5 + s.xs,
                runSpacing: s.md,
                children: [
                  if (flow != null)
                    SizedBox(
                      width: math.min(_kTrackMax, constraints.maxWidth),
                      child: ZenTaoStatusTrack(ticket: ticket, flow: flow),
                    ),
                  ZenTaoDetailActions(ticket: ticket),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
