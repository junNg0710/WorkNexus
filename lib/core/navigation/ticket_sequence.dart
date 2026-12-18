import 'package:flutter/widgets.dart';

/// The tickets of a list or board column, in the order it shows them. A row
/// below it opens its ticket with `openTicket(id, among: TicketSequence.of(context))`,
/// so the detail can step to the one before or after without going back to
/// the list.
class TicketSequence extends InheritedWidget {
  const TicketSequence({super.key, required this.ids, required super.child});

  final List<String> ids;

  /// The ids around [context], or null outside a list. Read when a ticket is
  /// opened; it does not rebuild the caller when the list changes.
  static List<String>? of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<TicketSequence>()?.ids;

  @override
  bool updateShouldNotify(TicketSequence oldWidget) => false;
}
