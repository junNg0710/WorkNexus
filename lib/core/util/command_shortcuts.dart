import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

bool get _isMac => defaultTargetPlatform == TargetPlatform.macOS;

/// ⌘[key] on macOS, Ctrl+[key] elsewhere, as a hint or a tooltip names it.
String commandShortcutLabel(String key) => _isMac ? '⌘$key' : 'Ctrl+$key';

/// Whether [event] presses one of [keys] with ⌘ or Ctrl held, and neither
/// Shift nor Alt (those make other shortcuts).
bool isCommandKeyDown(KeyEvent event, List<LogicalKeyboardKey> keys) {
  if (event is! KeyDownEvent || !keys.contains(event.logicalKey)) {
    return false;
  }
  final held = HardwareKeyboard.instance;
  return (held.isMetaPressed || held.isControlPressed) &&
      !held.isShiftPressed &&
      !held.isAltPressed;
}
