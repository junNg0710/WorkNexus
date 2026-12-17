import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/settings/app_settings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/util/hours_text.dart';
import '../../../../core/util/relative_time.dart';
import '../../../../core/util/ticket_flow_labels.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/value_objects/zentao_fact.dart';
import 'zentao_detail_field_row.dart';

/// One group of facts under "Show N more details": its heading over its
/// facts.
class ZenTaoFactGroupBlock extends StatelessWidget {
  const ZenTaoFactGroupBlock({
    super.key,
    required this.group,
    required this.values,
  });

  final ZenTaoFactGroup group;
  final List<ZenTaoFactValue> values;

  @override
  Widget build(BuildContext context) {
    final l = AppL10n.of(context);
    final s = context.spacing;
    return Padding(
      padding: EdgeInsets.fromLTRB(s.xl3, s.sm, s.md, s.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.only(top: s.sm, bottom: s.xxs),
            child: Text(
              switch (group) {
                ZenTaoFactGroup.where => l.ticketFactsWhere,
                ZenTaoFactGroup.happens => l.ticketFactsHappens,
                ZenTaoFactGroup.plan => l.ticketFactsPlan,
                ZenTaoFactGroup.history => l.ticketFactsHistory,
              },
              style: context.typography.bodySmStrong.copyWith(
                color: context.colors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          for (final value in values) _FactRow(value),
        ],
      ),
    );
  }
}

/// The facts with no value, named in one line.
class ZenTaoUnsetFacts extends StatelessWidget {
  const ZenTaoUnsetFacts({super.key, required this.unset});

  final List<ZenTaoFact> unset;

  @override
  Widget build(BuildContext context) {
    final l = AppL10n.of(context);
    final s = context.spacing;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: s.xl3, vertical: s.lg),
      child: Text(
        l.ticketNotSet(unset.map((f) => zenTaoFactLabel(l, f)).join(', ')),
        style: context.typography.bodySm.copyWith(
          color: context.colors.textSecondary,
        ),
      ),
    );
  }
}

class _FactRow extends ConsumerWidget {
  const _FactRow(this.value);

  final ZenTaoFactValue value;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppL10n.of(context);
    final format = ref.watch(appSettingsProvider.select((s) => s.dateFormat));
    final String text;
    if (value.text case final raw?) {
      text = value.fact == ZenTaoFact.resolution
          ? ticketResolutionLabel(l, raw) ?? raw
          : raw;
    } else if (value.at case final at?) {
      text = formatWhen(context, at, format: format);
    } else if (value.hours case final hours?) {
      text = l.ticketHoursValue(hoursText(hours));
    } else if (value.count case final count?) {
      text = l.ticketTimes(count);
    } else {
      text = '';
    }
    return ZenTaoDetailFieldRow(
      label: zenTaoFactLabel(l, value.fact),
      text: text,
    );
  }
}

String zenTaoFactLabel(AppL10n l, ZenTaoFact fact) => switch (fact) {
  ZenTaoFact.product => l.fieldProduct,
  ZenTaoFact.execution => l.fieldExecution,
  ZenTaoFact.task => l.task,
  ZenTaoFact.story => l.fieldStory,
  ZenTaoFact.fromBug => l.fieldFromBug,
  ZenTaoFact.branch => l.fieldBranch,
  ZenTaoFact.plan => l.fieldPlan,
  ZenTaoFact.openedBuild => l.fieldOpenedBuild,
  ZenTaoFact.os => l.fieldOs,
  ZenTaoFact.browser => l.fieldBrowser,
  ZenTaoFact.estimate => l.estimate,
  ZenTaoFact.plannedStart => l.ticketPlannedStart,
  ZenTaoFact.started => l.ticketStarted,
  ZenTaoFact.reopened => l.fieldReopened,
  ZenTaoFact.opened => l.fieldOpened,
  ZenTaoFact.resolved => l.fieldResolved,
  ZenTaoFact.resolution => l.resolution,
  ZenTaoFact.finished => l.fieldFinished,
  ZenTaoFact.closedBy => l.fieldClosedBy,
  ZenTaoFact.closed => l.fieldClosed,
  ZenTaoFact.updated => l.updated,
};
