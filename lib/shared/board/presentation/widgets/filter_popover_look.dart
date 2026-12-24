import 'package:flutter/widgets.dart';

/// How the filter popover draws itself, set once by `FilterPopover` and read
/// by its groups and chips: the 2.0 look ([flat]) on a ZenTao page, else the
/// app's own.
class FilterPopoverLook extends InheritedWidget {
  const FilterPopoverLook({
    super.key,
    required this.flat,
    this.peopleNote,
    required super.child,
  });

  /// Outlined chips under plain headings; the people groups each on their
  /// own, the first one carrying [peopleNote].
  final bool flat;

  /// Said after the first people group's name: that any one of the people
  /// groups matching is enough.
  final String? peopleNote;

  static FilterPopoverLook? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<FilterPopoverLook>();

  static bool flatOf(BuildContext context) => maybeOf(context)?.flat ?? false;

  @override
  bool updateShouldNotify(FilterPopoverLook oldWidget) =>
      flat != oldWidget.flat || peopleNote != oldWidget.peopleNote;
}
