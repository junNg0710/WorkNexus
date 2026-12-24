import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_count_badge.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/usecases/group_assigned_work.dart';
import '../util/work_urgency_look.dart';
import 'assigned_work_row.dart';

/// One group of the assigned work: its heading over the first few rows, with
/// the rest a tap away.
class AssignedWorkGroupSection extends StatefulWidget {
  const AssignedWorkGroupSection({
    super.key,
    required this.group,
    required this.compact,
  });

  final AssignedWorkGroup group;

  /// Little width: the rows keep their title and deadline only.
  final bool compact;

  @override
  State<AssignedWorkGroupSection> createState() =>
      _AssignedWorkGroupSectionState();
}

class _AssignedWorkGroupSectionState extends State<AssignedWorkGroupSection> {
  static const int _initialRows = 5;
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final s = context.spacing;
    final l = AppL10n.of(context);
    final (:urgency, :items) = widget.group;
    final hidden = items.length - _initialRows;
    final shown = _expanded ? items : items.take(_initialRows);
    return Padding(
      padding: EdgeInsets.all(s.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Heading(urgency: urgency, count: items.length),
          for (final item in shown)
            AssignedWorkRow(
              key: ValueKey(item.ticketId),
              item: item,
              urgency: urgency,
              compact: widget.compact,
            ),
          if (hidden > 0)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppButton.text(
                size: AppButtonSize.small,
                onPressed: () => setState(() => _expanded = !_expanded),
                child: Text(
                  _expanded ? l.workShowLess : l.workShowMore(hidden),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading({required this.urgency, required this.count});

  final WorkUrgency urgency;
  final int count;

  @override
  Widget build(BuildContext context) {
    final s = context.spacing;
    final color = urgency.color(context.colors);
    return Padding(
      padding: EdgeInsets.fromLTRB(s.md, s.md, s.md, s.sm),
      child: Row(
        children: [
          Icon(urgency.icon, size: context.sizes.iconMd, color: color),
          SizedBox(width: s.md),
          Flexible(
            child: Text(
              urgency.label(AppL10n.of(context)),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.typography.bodyStrong.copyWith(color: color),
            ),
          ),
          SizedBox(width: s.sm),
          AppCountBadge(count),
        ],
      ),
    );
  }
}
