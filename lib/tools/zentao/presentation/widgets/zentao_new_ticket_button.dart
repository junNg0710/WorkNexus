import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_button_theme.dart';
import '../../../../core/theme/chat_colors.dart';
import '../../../../core/util/command_shortcuts.dart';
import '../../../../core/widgets/app_button.dart';

/// "New bug" / "New task" at the end of a ZenTao page's header: the app's
/// filled button on the 2.0 fill, a shade deeper than the accent. ⌘/Ctrl+N
/// presses it while its page is on screen.
class ZenTaoNewTicketButton extends StatefulWidget {
  const ZenTaoNewTicketButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback onPressed;

  @override
  State<ZenTaoNewTicketButton> createState() => _ZenTaoNewTicketButtonState();
}

class _ZenTaoNewTicketButtonState extends State<ZenTaoNewTicketButton> {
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
    // Pages kept mounted off screen hold a button too: only the one on
    // screen takes the shortcut, and not under a dialog.
    if (!isCommandKeyDown(event, const [LogicalKeyboardKey.keyN]) ||
        !mounted ||
        !isPageInFront(context)) {
      return false;
    }
    widget.onPressed();
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final chat = context.chatColors;
    return Tooltip(
      message: commandShortcutLabel('N'),
      child: AppButton(
        size: AppButtonSize.small,
        icon: LucideIcons.plus300,
        style: context.buttons.filled.copyWith(
          backgroundColor: WidgetStatePropertyAll(chat.fill),
          foregroundColor: WidgetStatePropertyAll(chat.onFill),
          iconColor: WidgetStatePropertyAll(chat.onFill),
        ),
        onPressed: widget.onPressed,
        child: Text(widget.label),
      ),
    );
  }
}
