import 'package:flutter/material.dart';

import '../../../../core/domain/value_objects/ticket_flow.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/util/ticket_flow_labels.dart';
import '../../../../l10n/app_localizations.dart';
import 'preview_ink.dart';

/// Narrower than this only the current stage is named: four names would not
/// be read.
const double _kNamesWidth = 250;

/// A ticket's stages side by side, filled up to the current one in its
/// colour; [labelled] names each under its bar (the current one alone where
/// there is no room).
class TicketStepBar extends StatelessWidget {
  const TicketStepBar({
    super.key,
    required this.flow,
    required this.stage,
    this.labelled = true,
    this.thin = false,
  });

  final TicketFlow flow;

  /// The name of the current stage (`ticketStageLabel`).
  final String stage;

  final bool labelled;

  /// A hairline of them, for a row in a list of tickets.
  final bool thin;

  @override
  Widget build(BuildContext context) => Semantics(
    label: stage,
    excludeSemantics: true,
    child: !labelled
        ? _Bars(flow: flow, thin: thin)
        : LayoutBuilder(
            builder: (context, constraints) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              spacing: context.spacing.xs,
              children: [
                _Bars(flow: flow, thin: thin),
                if (constraints.maxWidth <= _kNamesWidth)
                  Align(
                    alignment: Alignment(
                      2 * flow.current / (flow.steps.length - 1) - 1,
                      0,
                    ),
                    child: _Name(stage, tone: flow.tone),
                  )
                else
                  _Names(flow: flow, stage: stage),
              ],
            ),
          ),
  );
}

class _Bars extends StatelessWidget {
  const _Bars({required this.flow, required this.thin});

  final TicketFlow flow;
  final bool thin;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = context.spacing;
    return Row(
      spacing: s.xs,
      children: [
        for (final (i, _) in flow.steps.indexed)
          Expanded(
            child: Container(
              height: thin ? context.sizes.ticketProgressBar : s.xs,
              decoration: BoxDecoration(
                color: i <= flow.current
                    ? ticketToneColor(c, flow.tone)
                    : PreviewInk.of(context).line,
                borderRadius: BorderRadius.circular(context.radii.dot),
              ),
            ),
          ),
      ],
    );
  }
}

class _Names extends StatelessWidget {
  const _Names({required this.flow, required this.stage});

  final TicketFlow flow;
  final String stage;

  @override
  Widget build(BuildContext context) {
    final l = AppL10n.of(context);
    return Row(
      spacing: context.spacing.xs,
      children: [
        for (final (i, step) in flow.steps.indexed)
          Expanded(
            child: i == flow.current
                ? _Name(stage, tone: flow.tone)
                : _Name(ticketStepLabel(l, step)),
          ),
      ],
    );
  }
}

/// The name of one stage, a little smaller where it would not fit; of the
/// current one in the colour of its [tone].
class _Name extends StatelessWidget {
  const _Name(this.text, {this.tone});

  final String text;
  final TicketTone? tone;

  @override
  Widget build(BuildContext context) {
    final ink = PreviewInk.of(context);
    final style = context.typography.caption;
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(
        text,
        maxLines: 1,
        style: switch (tone) {
          null => style.copyWith(color: ink.meta),
          final tone => style.copyWith(
            color: ink.words(context, tone),
            fontWeight: FontWeight.w600,
          ),
        },
      ),
    );
  }
}
