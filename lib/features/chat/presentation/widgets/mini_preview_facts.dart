import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_spacing.dart';
import 'preview_ink.dart';

/// A fact on a short preview's second line. Long text (a module, a person,
/// a branch, a description) [shrinks] to make room; a short fact (a level,
/// a count, a date, a build's platform) is never cut.
typedef MiniFact = ({
  String text,
  Color? color,
  FontWeight? weight,
  bool shrinks,
});

MiniFact miniFact(
  String text, {
  Color? color,
  FontWeight? weight,
  bool shrinks = false,
}) => (text: text, color: color, weight: weight, shrinks: shrinks);

/// [facts] in a line, a hairline between each two. When they do not fit,
/// the long ones give way, each by its share of their width; short facts
/// that still do not fit are left off at the end rather than cut.
class MiniPreviewFacts extends StatelessWidget {
  const MiniPreviewFacts({super.key, required this.facts, required this.style});

  final List<MiniFact> facts;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    if (facts.isEmpty) return const SizedBox.shrink();
    final s = context.spacing;
    final ink = PreviewInk.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    TextStyle styleOf(MiniFact f) =>
        style.copyWith(color: f.color, fontWeight: f.weight);
    double widthOf(MiniFact f) {
      final painter = TextPainter(
        text: TextSpan(text: f.text, style: styleOf(f)),
        textDirection: direction,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final width = painter.width.ceilToDouble();
      painter.dispose();
      return width;
    }

    // A hairline with room on either side.
    final rule = 2 * s.lg + 1;
    return LayoutBuilder(
      builder: (context, box) {
        final natural = [for (final f in facts) widthOf(f)];
        final widths = [...natural];
        var over =
            natural.fold<double>(0, (a, b) => a + b) +
            rule * (facts.length - 1) -
            box.maxWidth;
        final long = [
          for (final (i, f) in facts.indexed)
            if (f.shrinks) natural[i],
        ].fold<double>(0, (a, b) => a + b);
        if (over > 0 && long > 0) {
          final cut = math.min(over, long);
          for (final (i, f) in facts.indexed) {
            if (f.shrinks) widths[i] -= cut * natural[i] / long;
          }
          over -= cut;
        }
        final children = <Widget>[];
        var used = 0.0;
        for (final (i, f) in facts.indexed) {
          // Too little left of a long fact to read: it goes.
          if (f.shrinks && widths[i] < s.xl5) continue;
          final gap = children.isEmpty ? 0.0 : rule;
          if (used + gap + widths[i] > box.maxWidth + 0.5) break;
          if (children.isNotEmpty) {
            children.add(
              Padding(
                padding: EdgeInsets.symmetric(horizontal: s.lg),
                child: ColoredBox(
                  color: ink.line,
                  child: const SizedBox(width: 1, height: double.infinity),
                ),
              ),
            );
          }
          children.add(
            SizedBox(
              width: widths[i],
              child: Text(
                f.text,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: styleOf(f),
              ),
            ),
          );
          used += gap + widths[i];
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        );
      },
    );
  }
}
