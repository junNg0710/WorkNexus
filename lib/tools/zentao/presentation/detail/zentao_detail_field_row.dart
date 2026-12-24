import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';

/// Width of the label column of a ticket's Details.
const double kZenTaoFieldLabel = 104;

/// One field of a ticket's Details: its [label], then its value as [text]
/// in [color] after an optional [lead] (a dot, priority bars).
class ZenTaoDetailFieldRow extends StatelessWidget {
  const ZenTaoDetailFieldRow({
    super.key,
    required this.label,
    required this.text,
    this.lead,
    this.color,
    this.bold = false,
    this.tooltip,
  });

  final String label;
  final String text;
  final Widget? lead;
  final Color? color;
  final bool bold;

  /// What a short [text] (P1, S1) stands for, for a tooltip and screen
  /// readers.
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = context.spacing;
    final t = context.typography;
    final lead = this.lead;
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: s.xl6 - s.sm),
      child: Row(
        children: [
          SizedBox(
            width: kZenTaoFieldLabel,
            child: Text(label, style: t.body.copyWith(color: c.textSecondary)),
          ),
          Expanded(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: s.md, vertical: s.xs),
              child: _Named(
                name: tooltip,
                child: Row(
                  spacing: s.md,
                  children: [
                    ?lead,
                    Flexible(
                      child: Text(
                        text,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: t.body.copyWith(
                          color: color ?? c.textPrimary,
                          fontWeight: bold ? FontWeight.w600 : null,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// [child] under a tooltip and a screen-reader label of [name], when given.
class _Named extends StatelessWidget {
  const _Named({required this.name, required this.child});

  final String? name;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final name = this.name;
    if (name == null) return child;
    return Tooltip(
      message: name,
      child: Semantics(label: name, excludeSemantics: true, child: child),
    );
  }
}
