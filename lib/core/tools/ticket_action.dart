import 'package:flutter/widgets.dart';

/// Something a tool can do to a ticket from wherever it is shown, such as a
/// bug's "Resolve" on its card in a chat.
@immutable
class ToolTicketAction {
  const ToolTicketAction({
    required this.label,
    required this.icon,
    required this.run,
    this.primary = false,
    this.destructive = false,
  });

  final String label;
  final IconData icon;

  /// The one that moves the ticket on; at most one per ticket.
  final bool primary;

  /// Undoes work (cancelling a task), so it is set apart.
  final bool destructive;

  /// Asks for what the tool needs to know and does it; true once it is done,
  /// false when the user backed out or it failed (the tool has said why).
  /// [extra] is shown at the end of the form, for a question of the caller's.
  final Future<bool> Function(BuildContext context, {Widget? extra}) run;
}
