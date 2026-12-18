import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

bool get _isMac => defaultTargetPlatform == TargetPlatform.macOS;

/// ⌘[key] on macOS, Ctrl+[key] elsewhere, as a hint or a tooltip names it.
String commandShortcutLabel(String key) => _isMac ? '⌘$key' : 'Ctrl+$key';

/// Whether the platform's command key is held — ⌘ on macOS, Ctrl elsewhere —
/// and not the other one: on macOS, Ctrl+F or Ctrl+N moves the caret in text.
bool get isCommandHeld {
  final held = HardwareKeyboard.instance;
  return _isMac
      ? held.isMetaPressed && !held.isControlPressed
      : held.isControlPressed && !held.isMetaPressed;
}

/// Whether [event] presses one of [keys] with the command key held, and
/// neither Shift nor Alt (those make other shortcuts).
bool isCommandKeyDown(KeyEvent event, List<LogicalKeyboardKey> keys) {
  if (event is! KeyDownEvent || !keys.contains(event.logicalKey)) {
    return false;
  }
  final held = HardwareKeyboard.instance;
  return isCommandHeld && !held.isShiftPressed && !held.isAltPressed;
}

/// Whether the page [context] is in takes a page's shortcuts: it is on
/// screen (the viewport keeps others mounted, not ticking) and no dialog is
/// over it.
bool isPageInFront(BuildContext context) =>
    TickerMode.valuesOf(context).enabled &&
    (ModalRoute.isCurrentOf(context) ?? true);
