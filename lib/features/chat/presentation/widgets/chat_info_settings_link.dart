import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/entities/chat_conversation.dart';
import '../providers/chat_providers.dart';
import 'chat_group_settings_dialog.dart';
import 'chat_side_panel_frame.dart';

/// Opens the group's settings, for those who may change them.
class ChatInfoSettingsLink extends StatelessWidget {
  const ChatInfoSettingsLink({
    super.key,
    required this.thread,
    required this.chat,
  });

  final ChatThreadKey thread;
  final ChatConversation chat;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = context.spacing;
    final glyph = context.sizes.iconMd;
    return ChatPanelCard(
      padding: EdgeInsets.zero,
      child: InkWell(
        mouseCursor: WidgetStateMouseCursor.clickable,
        onTap: () =>
            ChatGroupSettingsDialog.show(context, thread: thread, chat: chat),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: s.xl2, vertical: s.xl),
          child: Row(
            spacing: s.xl,
            children: [
              Icon(
                LucideIcons.settings300,
                size: glyph,
                color: c.textSecondary,
              ),
              Expanded(
                child: Text(
                  AppL10n.of(context).chatGroupSettings,
                  style: context.typography.bodyStrong.copyWith(
                    color: c.textPrimary,
                  ),
                ),
              ),
              Icon(
                LucideIcons.chevronRight300,
                size: glyph,
                color: c.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
