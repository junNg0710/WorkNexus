import 'package:flutter/rendering.dart';

/// Where row [index] of the message list's [list] starts (in the list's
/// offsets) and how tall it is; estimated from the average row when it is
/// not laid out. Null when nothing is laid out.
({double start, double height, bool laidOut})? messageRowAt(
  RenderSliverMultiBoxAdaptor list,
  int index,
) {
  final first = list.firstChild;
  final last = list.lastChild;
  if (first == null || last == null) return null;
  for (RenderBox? box = first; box != null; box = list.childAfter(box)) {
    if (list.indexOf(box) != index) continue;
    final offset = list.childScrollOffset(box);
    if (offset == null) break;
    return (start: offset, height: box.size.height, laidOut: true);
  }
  final start = list.childScrollOffset(first);
  final lastOffset = list.childScrollOffset(last);
  if (start == null || lastOffset == null) return null;
  final firstIndex = list.indexOf(first);
  final lastIndex = list.indexOf(last);
  final end = lastOffset + last.size.height;
  final average = (end - start) / (lastIndex - firstIndex + 1);
  // Reversed or not, offsets grow with the index.
  return (
    start: index > lastIndex
        ? end + average * (index - lastIndex - 1)
        : start - average * (firstIndex - index),
    height: average,
    laidOut: false,
  );
}
