import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/domain/entities/ci_job.dart';
import '../../../../core/domain/entities/ci_job_leg.dart';
import '../../../../core/domain/value_objects/ci_job_state.dart';
import '../../../../core/theme/app_borders.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../l10n/app_localizations.dart';
import 'ci_job_labels.dart';
import 'merge_request_change_parts.dart';
import 'preview_ink.dart';

/// The branch a job built, as a chip, then "on test".
class CiBranchRow extends StatelessWidget {
  const CiBranchRow({super.key, required this.job});

  final CiJob job;

  @override
  Widget build(BuildContext context) {
    final l = AppL10n.of(context);
    final ink = PreviewInk.of(context);
    final quiet = context.typography.bodySm.copyWith(color: ink.meta);
    return Row(
      spacing: context.spacing.sm,
      children: [
        if (job.branch case final branch?) ...[
          Icon(
            LucideIcons.gitBranch300,
            size: context.sizes.iconSm,
            color: ink.meta,
          ),
          Flexible(child: BranchChip(branch)),
        ],
        if (job.environment case final environment?)
          Text.rich(
            TextSpan(
              children: [
                TextSpan(text: '${l.ciOn} '),
                TextSpan(
                  text: environment,
                  style: quiet.copyWith(
                    color: ink.text,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            maxLines: 1,
            style: quiet,
          ),
      ],
    );
  }
}

/// Each platform's leg of a job in a bordered list: how it went, on which
/// machine and how long; under it the build it uploaded, what it is doing,
/// or why it failed.
class CiJobLegs extends StatelessWidget {
  const CiJobLegs({super.key, required this.job});

  final CiJob job;

  @override
  Widget build(BuildContext context) {
    final ink = PreviewInk.of(context);
    final line = BorderSide(color: ink.line, width: context.borders.hairline);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.fromBorderSide(line),
        borderRadius: BorderRadius.circular(context.radii.sm),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, leg) in job.legs.indexed)
            DecoratedBox(
              decoration: BoxDecoration(
                border: i == 0 ? null : Border(top: line),
              ),
              child: _Leg(job: job, leg: leg),
            ),
        ],
      ),
    );
  }
}

class _Leg extends StatelessWidget {
  const _Leg({required this.job, required this.leg});

  final CiJob job;
  final CiJobLeg leg;

  @override
  Widget build(BuildContext context) {
    final l = AppL10n.of(context);
    final s = context.spacing;
    final ink = PreviewInk.of(context);
    final small = context.typography.bodySm;
    final quiet = small.copyWith(color: ink.meta);
    final color = ciStateColor(context, leg.state);
    final upload = job.uploads
        .where((u) => u.platform == leg.platform)
        .firstOrNull;
    final (detail, failed) = switch (leg.state) {
      CiJobState.succeeded when upload != null => (
        [
          upload.file,
          if (upload.size case final size?) _size(size),
          l.ciOnFirebase,
        ].join(', '),
        false,
      ),
      CiJobState.running => (job.lastLine, false),
      CiJobState.failed => (job.failure ?? job.lastLine, true),
      _ => (null, false),
    };
    final duration = ciDuration(l, leg.startedAt, leg.finishedAt);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: s.lg, vertical: s.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: s.lg,
        children: [
          Icon(
            ciStateGlyph(leg.state),
            size: context.sizes.iconSm,
            color: color,
            semanticLabel: ciStateName(l, leg.state),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: s.xxs,
              children: [
                Row(
                  spacing: s.md,
                  children: [
                    Text(
                      ciPlatformName(l, leg.platform),
                      style: small.copyWith(
                        color: ink.text,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      ciStateName(l, leg.state),
                      style: small.copyWith(color: color),
                    ),
                    const Spacer(),
                    if (leg.machine case final machine?)
                      Flexible(
                        child: Text(
                          machine,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: quiet,
                        ),
                      ),
                    if (duration != null) Text(duration, style: quiet),
                  ],
                ),
                if (detail != null)
                  Text(
                    detail,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: failed
                        ? small.copyWith(
                            color: ciStateColor(context, leg.state),
                          )
                        : quiet,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// "394.4 MB".
  static String _size(int bytes) {
    const units = ['B', 'KB', 'MB', 'GB'];
    var value = bytes.toDouble();
    var unit = 0;
    while (value >= 1024 && unit < units.length - 1) {
      value /= 1024;
      unit++;
    }
    return '${value.toStringAsFixed(unit == 0 ? 0 : 1)} ${units[unit]}';
  }
}
