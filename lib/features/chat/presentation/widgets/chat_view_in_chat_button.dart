import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/widgets/app_icon_button.dart';
import '../../../../l10n/app_localizations.dart';

/// "View in chat" as a small icon, on anything outside the chat that came in
/// a message.
class ChatViewInChatButton extends StatelessWidget {
  const ChatViewInChatButton({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AppIconButton(
    size: AppIconButtonSize.small,
    icon: LucideIcons.messageSquareShare300,
    tooltip: AppL10n.of(context).chatViewInChat,
    onPressed: onTap,
  );
}
