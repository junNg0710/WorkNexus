import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/usecases/describe_merge_request_change.dart';
import 'preview_ink.dart';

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
/// "1 of 2 approvals", "Approved".
String mergeRequestApprovalsText(AppL10n l, MergeRequestApprovals approvals) {
  final (:given, :required, :done) = approvals;
  return switch (required) {
    null => l.chatMrApprovals(given),
    1 when done => l.chatMrApproved,
    final of when done => l.chatMrApprovedOf(given, of),
    final of => l.chatMrApprovalsOf(given, of),
  };
}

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
    final label = mergeRequestApprovalsText(AppL10n.of(context), approvals);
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

/// A branch's name in a quiet chip, in the code font; the whole name in a
/// tooltip when it is cut short.
class BranchChip extends StatelessWidget {
  const BranchChip(this.name, {super.key});

  final String name;

  @override
  Widget build(BuildContext context) {
    final ink = PreviewInk.of(context);
    final t = context.typography;
    return Tooltip(
      message: name,
      waitDuration: const Duration(milliseconds: 500),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: context.spacing.sm,
          vertical: context.spacing.xxs,
        ),
        decoration: BoxDecoration(
          color: ink.meta.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(context.radii.xs),
        ),
        child: Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: t.mono.copyWith(fontSize: t.meta.fontSize, color: ink.text),
        ),
      ),
    );
  }
}
