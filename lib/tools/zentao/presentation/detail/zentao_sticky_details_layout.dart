import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The two-pane ticket page's columns inside its scroll view: [main] on the
/// left, [side] (the Details card) [sideWidth] wide on the right.
///
/// The side column scrolls up with the page until its top is [stickTop]
/// below the top of the scrolling area, then stays there while the main
/// column scrolls past, never leaving its own box. It is at most the
/// visible height less [stickTop] and [stickBottom] tall; [side] scrolls
/// inside itself past that.
///
/// Where it sits is worked out when painting, from where this box is in the
/// scroll view, so scrolling moves it without laying anything out again.
class ZenTaoStickyDetailsLayout extends MultiChildRenderObjectWidget {
  ZenTaoStickyDetailsLayout({
    super.key,
    required Widget main,
    required Widget side,
    required this.sideWidth,
    required this.gap,
    required this.viewportHeight,
    required this.stickTop,
    required this.stickBottom,
  }) : super(children: [main, side]);

  final double sideWidth;
  final double gap;

  /// The scrolling area's height, which caps the side column's.
  final double viewportHeight;
  final double stickTop;
  final double stickBottom;

  @override
  RenderZenTaoStickyDetails createRenderObject(BuildContext context) =>
      RenderZenTaoStickyDetails(
        scroll: Scrollable.maybeOf(context)?.position,
        sideWidth: sideWidth,
        gap: gap,
        viewportHeight: viewportHeight,
        stickTop: stickTop,
        stickBottom: stickBottom,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderZenTaoStickyDetails renderObject,
  ) {
    renderObject
      ..scroll = Scrollable.maybeOf(context)?.position
      ..sideWidth = sideWidth
      ..gap = gap
      ..viewportHeight = viewportHeight
      ..stickTop = stickTop
      ..stickBottom = stickBottom;
  }
}

class RenderZenTaoStickyDetails extends RenderBox
    with
        ContainerRenderObjectMixin<
          RenderBox,
          ContainerBoxParentData<RenderBox>
        >,
        RenderBoxContainerDefaultsMixin<
          RenderBox,
          ContainerBoxParentData<RenderBox>
        > {
  RenderZenTaoStickyDetails({
    required this._scroll,
    required this._sideWidth,
    required this._gap,
    required this._viewportHeight,
    required this._stickTop,
    required this._stickBottom,
  });

  ScrollPosition? _scroll;
  set scroll(ScrollPosition? value) {
    if (value == _scroll) return;
    if (attached) _scroll?.removeListener(markNeedsPaint);
    _scroll = value;
    if (attached) _scroll?.addListener(markNeedsPaint);
    markNeedsPaint();
  }

  double _sideWidth;
  set sideWidth(double value) {
    if (value == _sideWidth) return;
    _sideWidth = value;
    markNeedsLayout();
  }

  double _gap;
  set gap(double value) {
    if (value == _gap) return;
    _gap = value;
    markNeedsLayout();
  }

  double _viewportHeight;
  set viewportHeight(double value) {
    if (value == _viewportHeight) return;
    _viewportHeight = value;
    markNeedsLayout();
  }

  double _stickTop;
  set stickTop(double value) {
    if (value == _stickTop) return;
    _stickTop = value;
    markNeedsLayout();
  }

  double _stickBottom;
  set stickBottom(double value) {
    if (value == _stickBottom) return;
    _stickBottom = value;
    markNeedsLayout();
  }

  RenderBox get _main => firstChild!;
  RenderBox get _side => lastChild!;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _scroll?.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _scroll?.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! ContainerBoxParentData<RenderBox>) {
      child.parentData = _ColumnParentData();
    }
  }

  BoxParentData _data(RenderBox child) => child.parentData! as BoxParentData;

  double get _mainWidth =>
      math.max(0, constraints.maxWidth - _sideWidth - _gap);

  @override
  void performLayout() {
    final width = constraints.maxWidth;
    _main.layout(
      BoxConstraints.tightFor(width: _mainWidth),
      parentUsesSize: true,
    );
    _side.layout(
      BoxConstraints(
        minWidth: _sideWidth,
        maxWidth: _sideWidth,
        maxHeight: math.max(0, _viewportHeight - _stickTop - _stickBottom),
      ),
      parentUsesSize: true,
    );
    size = constraints.constrain(
      Size(width, math.max(_main.size.height, _side.size.height)),
    );
    _data(_main).offset = Offset.zero;
    _data(_side).offset = Offset(_mainWidth + _gap, _sideTop());
  }

  /// How far down this box the side column sits: none while this box's top
  /// is lower than [_stickTop] in the scrolling area, then as far as keeps
  /// it [_stickTop] below the area's top, but never past this box's end.
  double _sideTop() {
    final viewport = RenderAbstractViewport.maybeOf(this);
    if (viewport == null || !hasSize) return 0;
    final top = localToGlobal(Offset.zero, ancestor: viewport).dy;
    final room = math.max(0.0, size.height - _side.size.height);
    return (_stickTop - top).clamp(0.0, room);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    // Kept on the child's offset too, so taps, menus and tooltips inside the
    // Details card find it where it is drawn.
    _data(_side).offset = Offset(_mainWidth + _gap, _sideTop());
    defaultPaint(context, offset);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  double computeMinIntrinsicHeight(double width) => math.max(
    _main.getMinIntrinsicHeight(math.max(0, width - _sideWidth - _gap)),
    _side.getMinIntrinsicHeight(_sideWidth),
  );

  @override
  double computeMaxIntrinsicHeight(double width) => math.max(
    _main.getMaxIntrinsicHeight(math.max(0, width - _sideWidth - _gap)),
    _side.getMaxIntrinsicHeight(_sideWidth),
  );
}

class _ColumnParentData extends ContainerBoxParentData<RenderBox> {}
