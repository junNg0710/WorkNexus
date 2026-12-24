import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A part of a list row that hangs out of the row, over the one below. It
/// paints there by itself, but a row is only pointed at within its own
/// bounds: a [SliverOverhangs] around the rows finds this one.
class MessageOverhang extends SingleChildRenderObjectWidget {
  const MessageOverhang({super.key, required Widget super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderOverhang();
}

/// Around a list's rows: what hangs out of one ([MessageOverhang]) gets the
/// pointer before the row it hangs over.
class SliverOverhangs extends SingleChildRenderObjectWidget {
  const SliverOverhangs({super.key, required Widget sliver})
    : super(child: sliver);

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSliverOverhangs();
}

class _RenderOverhang extends RenderProxyBox {
  _RenderSliverOverhangs? _rows;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    RenderObject? above = parent;
    while (above != null && above is! _RenderSliverOverhangs) {
      above = above.parent;
    }
    if (above is _RenderSliverOverhangs) _rows = above.._hanging.add(this);
  }

  @override
  void detach() {
    _rows?._hanging.remove(this);
    _rows = null;
    super.detach();
  }
}

class _RenderSliverOverhangs extends RenderProxySliver {
  final _hanging = <_RenderOverhang>{};

  @override
  bool hitTestChildren(
    SliverHitTestResult result, {
    required double mainAxisPosition,
    required double crossAxisPosition,
  }) {
    if (_hanging.isNotEmpty) {
      final at = _paintPosition(mainAxisPosition, crossAxisPosition);
      for (final part in _hanging) {
        if (!part.hasSize) continue;
        final hit = BoxHitTestResult.wrap(result).addWithPaintTransform(
          transform: part.getTransformTo(this),
          position: at,
          hitTest: (result, position) =>
              part.hitTest(result, position: position),
        );
        if (hit) return true;
      }
    }
    return super.hitTestChildren(
      result,
      mainAxisPosition: mainAxisPosition,
      crossAxisPosition: crossAxisPosition,
    );
  }

  /// Where a hit-test position is in this sliver's own drawing, whose origin
  /// is its top left whichever way the list grows.
  Offset _paintPosition(double main, double cross) {
    final extent = geometry?.paintExtent ?? 0;
    return switch (applyGrowthDirectionToAxisDirection(
      constraints.axisDirection,
      constraints.growthDirection,
    )) {
      AxisDirection.down => Offset(cross, main),
      AxisDirection.up => Offset(cross, extent - main),
      AxisDirection.right => Offset(main, cross),
      AxisDirection.left => Offset(extent - main, cross),
    };
  }
}
