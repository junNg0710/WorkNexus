import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The pieces of a `BoardToolbarLayout`. [scopesMenu] and [modesCompact] are
/// the narrow forms of [scopes] and [modes].
enum BoardToolbarSlot {
  scopes,
  scopesMenu,
  filters,
  search,
  refresh,
  modes,
  modesCompact,
}

/// The render box of `BoardToolbarLayout`: picks the widest form of the row
/// that fits and lays it out.
class RenderBoardToolbar extends RenderBox
    with SlottedContainerRenderObjectMixin<BoardToolbarSlot, RenderBox> {
  RenderBoardToolbar(this._gap);

  double _gap;
  double get gap => _gap;
  set gap(double value) {
    if (value == _gap) return;
    _gap = value;
    markNeedsLayout();
  }

  /// The widest the search grows here ([searchMaxWidth] unless set).
  double get maxSearchWidth => _maxSearchWidth;
  double _maxSearchWidth = searchMaxWidth;
  set maxSearchWidth(double value) {
    if (value == _maxSearchWidth) return;
    _maxSearchWidth = value;
    markNeedsLayout();
  }

  /// When set, the search takes this much plus half of what is left over,
  /// the other half staying empty (the 2.0 toolbar's spacer); else all of it.
  double? get searchBasis => _searchBasis;
  double? _searchBasis;
  set searchBasis(double? value) {
    if (value == _searchBasis) return;
    _searchBasis = value;
    markNeedsLayout();
  }

  /// Narrower than this, the search leaves the row instead of squeezing.
  static const searchMinWidth = 160.0;
  static const searchMaxWidth = 480.0;

  /// Widest first: the first that fits is used, else the last.
  static const _layouts = [
    (
      [BoardToolbarSlot.scopes, BoardToolbarSlot.filters],
      [BoardToolbarSlot.refresh, BoardToolbarSlot.modes],
    ),
    (
      [BoardToolbarSlot.scopes, BoardToolbarSlot.filters],
      [BoardToolbarSlot.refresh, BoardToolbarSlot.modesCompact],
    ),
    (
      [BoardToolbarSlot.scopesMenu, BoardToolbarSlot.filters],
      [BoardToolbarSlot.refresh, BoardToolbarSlot.modesCompact],
    ),
  ];

  List<RenderBox> _shown = const [];

  /// The pieces laid out, painted and hit in the form that fits.
  List<RenderBox> get shown => _shown;

  RenderBox? get _search => childForSlot(BoardToolbarSlot.search);

  /// Every piece but the search, which takes its width from the row.
  Iterable<RenderBox> get _sized => children.where((box) => box != _search);

  (List<RenderBox>, List<RenderBox>) _boxes(
    (List<BoardToolbarSlot>, List<BoardToolbarSlot>) layout,
  ) => (
    [for (final slot in layout.$1) ?childForSlot(slot)],
    [for (final slot in layout.$2) ?childForSlot(slot)],
  );

  double _rowWidth(Iterable<double> widths) => widths.isEmpty
      ? 0
      : widths.reduce((a, b) => a + b) + _gap * (widths.length - 1);

  double _intrinsicWidth(
    (List<BoardToolbarSlot>, List<BoardToolbarSlot>) layout,
  ) {
    final (left, right) = _boxes(layout);
    return _rowWidth([
      for (final box in [...left, ...right])
        box.getMaxIntrinsicWidth(double.infinity),
    ]);
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      _intrinsicWidth(_layouts.last);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _intrinsicWidth(_layouts.first) +
      (_search == null ? 0 : _gap + _maxSearchWidth);

  @override
  double computeMinIntrinsicHeight(double width) =>
      computeMaxIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) => _sized.fold(
    0,
    (h, box) => math.max(h, box.getMaxIntrinsicHeight(double.infinity)),
  );

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    final natural = BoxConstraints(maxHeight: constraints.maxHeight);
    final height = _sized.fold(
      0.0,
      (h, box) => math.max(h, box.getDryLayout(natural).height),
    );
    return constraints.constrain(
      Size(
        constraints.hasBoundedWidth
            ? constraints.maxWidth
            : computeMaxIntrinsicWidth(height),
        height,
      ),
    );
  }

  @override
  void performLayout() {
    // Each piece at its own width first: that is what decides the fold.
    final natural = BoxConstraints(maxHeight: constraints.maxHeight);
    for (final box in _sized) {
      box.layout(natural, parentUsesSize: true);
    }
    final maxWidth = constraints.hasBoundedWidth
        ? constraints.maxWidth
        : double.infinity;
    final search = _search;
    double width(List<RenderBox> boxes) =>
        _rowWidth([for (final b in boxes) b.size.width]);

    // The widest form that still leaves the search its minimum, else the
    // widest that fits without it, else the narrowest.
    var (left, right) = _boxes(_layouts.last);
    var withSearch = false;
    for (final wantSearch in [if (search != null) true, false]) {
      final extra = wantSearch ? _gap + searchMinWidth : 0;
      final fit = _layouts
          .map(_boxes)
          .where((form) => width([...form.$1, ...form.$2]) + extra <= maxWidth);
      if (fit.isNotEmpty) {
        (left, right) = fit.first;
        withSearch = wantSearch;
        break;
      }
    }

    final leftWidth = width(left);
    final rightWidth = width(right);
    var searchWidth = 0.0;
    if (withSearch && search != null) {
      final room =
          maxWidth - leftWidth - rightWidth - _gap * (left.isEmpty ? 1 : 2);
      final basis = _searchBasis;
      final share = basis == null || room <= basis ? room : (room + basis) / 2;
      searchWidth = room.isFinite
          ? math.min(share, _maxSearchWidth)
          : _maxSearchWidth;
      search.layout(
        BoxConstraints.tightFor(width: searchWidth).enforce(natural),
        parentUsesSize: true,
      );
    }

    var height = 0.0;
    for (final box in [...left, ...right, if (withSearch) ?search]) {
      height = math.max(height, box.size.height);
    }
    size = constraints.constrain(
      Size(
        maxWidth.isFinite
            ? maxWidth
            : _rowWidth([
                for (final b in [...left, ...right]) b.size.width,
                if (withSearch) searchWidth,
              ]),
        height,
      ),
    );

    var x = 0.0;
    for (final box in left) {
      _place(box, x);
      x += box.size.width + _gap;
    }
    if (withSearch && search != null) _place(search, x);
    x = size.width - rightWidth;
    for (final box in right) {
      _place(box, x);
      x += box.size.width + _gap;
    }
    _shown = [...left, if (withSearch) ?search, ...right];
  }

  void _place(RenderBox box, double x) {
    (box.parentData! as BoxParentData).offset = Offset(
      x,
      (size.height - box.size.height) / 2,
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final box in _shown) {
      context.paintChild(
        box,
        offset + (box.parentData! as BoxParentData).offset,
      );
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final box in _shown.reversed) {
      final offset = (box.parentData! as BoxParentData).offset;
      final hit = result.addWithPaintOffset(
        offset: offset,
        position: position,
        hitTest: (result, local) => box.hitTest(result, position: local),
      );
      if (hit) return true;
    }
    return false;
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) =>
      _shown.forEach(visitor);
}
