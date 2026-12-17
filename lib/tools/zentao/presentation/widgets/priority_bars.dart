import 'package:flutter/material.dart';

import '../../../../core/domain/value_objects/priority.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/semantic.dart';

/// A priority as four rising bars, as many lit as it is urgent, in its
/// colour; [label] names it for a tooltip and screen readers.
class PriorityBars extends StatelessWidget {
  const PriorityBars(this.priority, {super.key, required this.label});

  final Priority priority;
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final z = context.sizes;
    final lit = Priority.values.length - priority.level;
    final color = priorityColor(c, priority);
    return Tooltip(
      message: label,
      waitDuration: const Duration(milliseconds: 400),
      child: Semantics(
        label: label,
        excludeSemantics: true,
        child: SizedBox(
          height: z.priorityBars,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: context.radii.dot,
            children: [
              for (var i = 0; i < Priority.values.length; i++)
                Container(
                  width: z.priorityBar,
                  // 4, 6.5, 9 and 11.5 high at the default size.
                  height: z.priorityBars * (4 + 2.5 * i) / 12,
                  decoration: BoxDecoration(
                    color: i < lit ? color : c.borderStrong,
                    borderRadius: BorderRadius.circular(context.radii.dot / 2),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
