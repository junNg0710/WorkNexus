import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/util/command_shortcuts.dart';
import 'chat_search_actions.dart';

/// ⌘/Ctrl+F while the chat of [accountId] is on screen, wherever the caret
/// is (the message input included): searches the open chat, else the list.
class ChatFindShortcut extends ConsumerStatefulWidget {
  const ChatFindShortcut({super.key, required this.accountId});

  final String accountId;

  @override
  ConsumerState<ChatFindShortcut> createState() => _ChatFindShortcutState();
}

class _ChatFindShortcutState extends ConsumerState<ChatFindShortcut> {
  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    super.dispose();
  }

  bool _onKey(KeyEvent event) {
    // The viewport keeps the chat mounted while another place is shown; a
    // dialog over it (the image viewer) has the keys to itself.
    if (!isCommandKeyDown(event, const [LogicalKeyboardKey.keyF]) ||
        !mounted ||
        !isPageInFront(context)) {
      return false;
    }
    findInChat(ref, widget.accountId);
    return true;
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
