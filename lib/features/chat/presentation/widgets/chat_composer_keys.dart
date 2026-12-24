import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// The keys a composer takes before its editor: Enter sends (Shift+Enter is
/// a new line), Esc drops what is held, Cmd/Ctrl+V pastes files too,
/// Cmd/Ctrl+Shift+X turns Markdown on and off.
class ChatComposerKeys {
  const ChatComposerKeys({
    required this.onMention,
    required this.onSend,
    required this.onEscape,
    required this.onPaste,
    required this.onToggleMarkdown,
  });

  /// Offered every key first: the open @mention list picks with them.
  /// Answers whether it took the key.
  final bool Function(LogicalKeyboardKey key) onMention;
  final VoidCallback onSend;

  /// Answers whether there was something to drop.
  final bool Function() onEscape;
  final VoidCallback onPaste;
  final VoidCallback onToggleMarkdown;

  /// Null leaves the key to the editor.
  KeyEventResult? handle(KeyEvent event) {
    if (event is KeyUpEvent) return null;
    final keys = HardwareKeyboard.instance;
    final key = event.logicalKey;
    final enter =
        (key == LogicalKeyboardKey.enter ||
            key == LogicalKeyboardKey.numpadEnter) &&
        !keys.isShiftPressed;
    // Holding Enter must not type line breaks after the send.
    if (event is KeyRepeatEvent) return enter ? KeyEventResult.handled : null;
    if (onMention(key)) return KeyEventResult.handled;
    if (enter) {
      onSend();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape && onEscape()) {
      return KeyEventResult.handled;
    }
    if (!keys.isMetaPressed && !keys.isControlPressed) return null;
    if (key == LogicalKeyboardKey.keyX && keys.isShiftPressed) {
      onToggleMarkdown();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyV) {
      // The clipboard can only be inspected asynchronously, so paste is taken
      // over: attachments wait in the input, plain text is inserted by hand.
      onPaste();
      return KeyEventResult.handled;
    }
    return null;
  }
}
