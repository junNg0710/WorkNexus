import 'package:flutter/material.dart';

import '../../../../core/domain/value_objects/priority.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/semantic.dart';
import '../../../../core/util/labels.dart';
import '../../../../core/util/zentao_labels.dart';
import '../../../../l10n/app_localizations.dart';

/// What a 1–4 level means, which decides its colors and labels.
enum EditorLevel { severity, priority }

/// A pick of 1–4 (severity or priority) as a row of chips tinted like the
/// board's severity and priority tags; the picked one is filled.
class EditorLevelInput extends StatelessWidget {
  const EditorLevelInput({
    super.key,
    required this.level,
    required this.value,
    required this.onChanged,
  });

  final EditorLevel level;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final s = context.spacing;
    final l = AppL10n.of(context);
    return Row(
      children: [
        for (var i = 1; i <= 4; i++) ...[
          if (i > 1) SizedBox(width: s.sm),
          Expanded(
            child: _Chip(
              label: _label(i),
              name: _name(l, i),
              color: _color(context.colors, i),
              selected: value == i,
              onTap: () => onChanged(i),
            ),
          ),
        ],
      ],
    );
  }

  /// S1…S4 / P1…P4, as the List shows them.
  String _label(int i) => switch (level) {
    EditorLevel.severity => severityCode(i),
    EditorLevel.priority => priorityCode(Priority.fromLevel(i - 1)),
  };

  /// What the short label stands for: "Severity 1, Critical".
  String? _name(AppL10n l, int i) => switch (level) {
    EditorLevel.severity => switch (zentaoSeverityLabel(i)) {
      final name? => l.ticketSeverityName(i, name),
      null => null,
    },
    EditorLevel.priority => l.ticketPriorityName(
      i,
      priorityName(l, Priority.fromLevel(i - 1)),
    ),
  };

  Color _color(AppColors c, int i) => switch (level) {
    EditorLevel.severity => severityColor(c, i) ?? c.textTertiary,
    EditorLevel.priority => priorityColor(c, Priority.fromLevel(i - 1)),
  };
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.name,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;

  /// The full name, for a tooltip and screen readers.
  final String? name;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = context.spacing;
    final radius = BorderRadius.circular(context.radii.md);
    final name = this.name;
    final chip = Material(
      color: selected ? c.mixT(color, 0.16) : c.surfaceSubtle,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: selected ? c.mixT(color, 0.6) : c.border),
      ),
      child: InkWell(
        mouseCursor: WidgetStateMouseCursor.clickable,
        onTap: onTap,
        borderRadius: radius,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: s.xs, vertical: s.sm),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: s.sm,
                height: s.sm,
                decoration: BoxDecoration(
                  color: selected ? color : c.mixT(color, 0.5),
                  shape: BoxShape.circle,
                ),
              ),
              SizedBox(width: s.xs),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.typography.badge.copyWith(
                    color: selected ? color : c.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (name == null) return chip;
    // The tooltip also names it to screen readers; the chip keeps its tap.
    return Tooltip(message: name, child: chip);
  }
}
