import 'package:flutter/widgets.dart';

/// How wide the chat must be for all that stands beside its messages and in
/// its header, and for the part of it that comes first.
const double kChatWideRoom = 760;
const double kChatWordsRoom = 560;

/// Measures the chat around its message list and tells the rows whether it is
/// too narrow to keep room for buttons beside a message, so that none of them
/// has to measure; they rebuild only when that changes.
class MessageRoomScope extends StatefulWidget {
  const MessageRoomScope({super.key, required this.child});

  final Widget child;

  static bool isNarrow(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Room>()?.narrow ?? false;

  /// Told when the list's rows moved without a scroll, as when one below
  /// grew or went; null outside a chat's messages.
  static Listenable? moves(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_Room>()?.moves;

  @override
  State<MessageRoomScope> createState() => _MessageRoomScopeState();
}

class _MessageRoomScopeState extends State<MessageRoomScope> {
  final _moves = _Moves();

  @override
  void dispose() {
    _moves.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => _Room(
      narrow: constraints.maxWidth < kChatWordsRoom,
      moves: _moves,
      child: NotificationListener<ScrollMetricsNotification>(
        onNotification: (n) {
          if (n.depth == 0) _moves.tell();
          return false;
        },
        child: widget.child,
      ),
    ),
  );
}

class _Moves extends ChangeNotifier {
  void tell() => notifyListeners();
}

class _Room extends InheritedWidget {
  const _Room({
    required this.narrow,
    required this.moves,
    required super.child,
  });

  final bool narrow;
  final Listenable moves;

  @override
  bool updateShouldNotify(_Room old) => narrow != old.narrow;
}
