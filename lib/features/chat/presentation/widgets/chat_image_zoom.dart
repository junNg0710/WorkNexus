import 'package:flutter/widgets.dart';

extension ChatImageZoom on TransformationController {
  /// Scales by [factor] while what is at [point] of the view stays there:
  /// it is moved to the origin, scaled and moved back.
  void zoomAbout(Offset point, {required double factor}) {
    final focal = toScene(point);
    value = value.clone()
      ..translateByDouble(focal.dx, focal.dy, 0, 1)
      ..scaleByDouble(factor, factor, 1, 1)
      ..translateByDouble(-focal.dx, -focal.dy, 0, 1);
  }
}
