import 'package:flutter/material.dart';

import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/chat_colors.dart';
import '../../../../core/widgets/hover_surface.dart';
import '../../../../l10n/app_localizations.dart';

/// "View in chat", on something in the side panel that comes from a message.
class ChatViewInChatLink extends StatelessWidget {
  const ChatViewInChatLink({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => HoverSurface(
    onTap: onTap,
    padding: EdgeInsets.symmetric(
      horizontal: context.spacing.xs,
      vertical: context.spacing.xs,
    ),
    borderRadius: BorderRadius.circular(context.radii.sm),
    child: Text(
      AppL10n.of(context).chatViewInChat,
      style: context.typography.secondary.copyWith(
        color: context.chatColors.ink,
        fontWeight: FontWeight.w500,
        decoration: TextDecoration.underline,
        decorationColor: context.chatColors.ink,
      ),
    ),
  );
}
