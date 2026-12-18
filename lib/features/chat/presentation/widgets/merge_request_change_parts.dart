import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/usecases/describe_merge_request_change.dart';

/// Lines added against lines removed, in [DescribeMergeRequestChange.cells]
/// squares as GitLab and GitHub draw them.
class MergeRequestChangeBar extends StatelessWidget {
  const MergeRequestChangeBar({
    super.key,
    required this.added,
    required this.plus,
    required this.minus,
  });

  final int added;
  final Color plus;
  final Color minus;

  @override
  Widget build(BuildContext context) {
    final side = context.sizes.mrChangeCell;
    final radius = BorderRadius.circular(context.radii.dot);
    return ExcludeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: context.spacing.xxs,
        children: [
          for (var i = 0; i < DescribeMergeRequestChange.cells; i++)
            DecoratedBox(
              decoration: BoxDecoration(
                color: i < added ? plus : minus,
                borderRadius: radius,
              ),
              child: SizedBox.square(dimension: side),
            ),
        ],
      ),
    );
  }
}

/// How many approvals a merge request has, and of how many it needs.
class MergeRequestApprovalsLabel extends StatelessWidget {
  const MergeRequestApprovalsLabel({
    super.key,
    required this.approvals,
    required this.style,
    required this.color,
  });

  final MergeRequestApprovals approvals;
  final TextStyle style;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final l = AppL10n.of(context);
    final (:given, :required, :done) = approvals;
    final label = switch (required) {
      null => l.chatMrApprovals(given),
      1 when done => l.chatMrApproved,
      final of when done => l.chatMrApprovedOf(given, of),
      final of => l.chatMrApprovalsOf(given, of),
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: context.spacing.xs,
      children: [
        Icon(LucideIcons.check300, size: context.sizes.iconSm, color: color),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style.copyWith(color: color, fontWeight: FontWeight.w500),
          ),
        ),
      ],
    );
  }
}
