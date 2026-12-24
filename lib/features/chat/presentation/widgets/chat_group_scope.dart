import 'package:flutter/widgets.dart';

/// Whether the chat drawn below is a group: there an `@all` calls everyone
/// and is drawn like a mention.
class ChatGroupScope extends InheritedWidget {
  const ChatGroupScope({super.key, required this.group, required super.child});

  final bool group;

  /// False outside a chat.
  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ChatGroupScope>()?.group ??
      false;

  @override
  bool updateShouldNotify(ChatGroupScope old) => group != old.group;
}
