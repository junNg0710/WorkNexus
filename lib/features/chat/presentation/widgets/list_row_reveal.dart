import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../../../core/theme/app_motion.dart';
import 'message_list_anchor.dart';

/// Estimates get closer with each try, so a few are enough.
const int _kTries = 12;

/// Brings row [index] of the lazily built list behind [scroll] into view, if
/// it is not, with [margin] to the edge it was beyond. Gliding to a row
/// nearby; one not laid out yet is looked for from frame to frame.
Future<void> revealListRow(
  ScrollController scroll,
  int index, {
  double margin = 0,
}) async {
  for (var i = 0; i < _kTries && scroll.hasClients; i++) {
    final list = messageListSliver(scroll);
    final first = list?.firstChild;
    final last = list?.lastChild;
    if (list == null || first == null || last == null) return;
    final position = scroll.position;
    double inBounds(double pixels) =>
        pixels.clamp(position.minScrollExtent, position.maxScrollExtent);
    double startOf(RenderBox row) =>
        list.constraints.precedingScrollExtent +
        (list.childScrollOffset(row) ?? 0);

    final from = list.indexOf(first);
    final to = list.indexOf(last);
    final end = startOf(last) + last.size.height;
    if (index < from || index > to) {
      final average = (end - startOf(first)) / (to - from + 1);
      scroll.jumpTo(
        inBounds(
          index > to
              ? end + average * (index - to) - position.viewportDimension
              : startOf(first) - average * (from - index),
        ),
      );
      await WidgetsBinding.instance.endOfFrame;
      continue;
    }
    RenderBox? row = first;
    while (row != null && list.indexOf(row) != index) {
      row = list.childAfter(row);
    }
    if (row == null) return;
    final top = startOf(row);
    final target = inBounds(
      position.pixels.clamp(
        math.min(
          top + row.size.height + margin - position.viewportDimension,
          top - margin,
        ),
        top - margin,
      ),
    );
    if ((target - position.pixels).abs() < 1) return;
    if (i > 0) return scroll.jumpTo(target);
    return scroll.animateTo(
      target,
      duration: AppMotion.base,
      curve: AppMotion.enter,
    );
  }
}
