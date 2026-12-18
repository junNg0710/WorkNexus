import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../util/command_shortcuts.dart';

/// ⌘/Ctrl+1–9 (Quill: headings) and ⌘/Ctrl+F (Quill: its search dialog).
const _appKeys = [
  LogicalKeyboardKey.digit1,
  LogicalKeyboardKey.digit2,
  LogicalKeyboardKey.digit3,
  LogicalKeyboardKey.digit4,
  LogicalKeyboardKey.digit5,
  LogicalKeyboardKey.digit6,
  LogicalKeyboardKey.digit7,
  LogicalKeyboardKey.digit8,
  LogicalKeyboardKey.digit9,
  LogicalKeyboardKey.keyF,
];

/// For a Quill editor's `onKeyPressed`: takes the keys the app owns, which
/// Quill binds too, so it does not also act on them. ⌘/Ctrl+1–9 go to a
/// place in the rail and ⌘/Ctrl+F finds on the page; the app's handlers have
/// had them already (the keyboard's handlers run before the focused widget).
/// Null leaves the key to the editor.
KeyEventResult? keepAppKeysFromEditor(KeyEvent event) {
  if (event is KeyUpEvent || !isCommandHeld) return null;
  return _appKeys.contains(event.logicalKey) ? KeyEventResult.handled : null;
}
