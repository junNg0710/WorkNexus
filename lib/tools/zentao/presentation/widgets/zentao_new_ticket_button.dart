import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_button_theme.dart';
import '../../../../core/theme/chat_colors.dart';
import '../../../../core/widgets/app_button.dart';

/// "New bug" / "New task" at the end of a ZenTao page's header: the app's
/// filled button on the 2.0 fill, a shade deeper than the accent.
class ZenTaoNewTicketButton extends StatelessWidget {
  const ZenTaoNewTicketButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final chat = context.chatColors;
    return AppButton(
      size: AppButtonSize.small,
      icon: LucideIcons.plus300,
      style: context.buttons.filled.copyWith(
        backgroundColor: WidgetStatePropertyAll(chat.fill),
        foregroundColor: WidgetStatePropertyAll(chat.onFill),
        iconColor: WidgetStatePropertyAll(chat.onFill),
      ),
      onPressed: onPressed,
      child: Text(label),
    );
  }
}
