import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/error/result.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_icon_button.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/entities/chat_message.dart';
import '../../domain/entities/chat_user.dart';
import '../providers/chat_providers.dart';
import 'chat_message_byline.dart';
import 'chat_panels.dart';
import 'chat_side_panel_frame.dart';
import 'chat_snack.dart';
import 'chat_view_in_chat_button.dart';
import 'pinned_message_content.dart';

/// One pinned message: who wrote it and when, and what it says or carries. A
/// tap goes to it in the chat; for who may pin there is an unpin button.
class PinnedMessageCard extends ConsumerWidget {
  const PinnedMessageCard({
    super.key,
    required this.thread,
    required this.message,
    required this.users,
  });

  final ChatThreadKey thread;
  final ChatMessage message;
  final Map<int, ChatUser> users;

  Future<void> _unpin(BuildContext context, WidgetRef ref) async {
    final result = await ref
        .read(chatControllerProvider)
        .setPinned(message, pinned: false);
    if (result case Err(:final failure)) {
      if (context.mounted) showChatFailure(context, failure);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.spacing;
    final l = AppL10n.of(context);
    final serverId = message.serverId;
    final jump = serverId == null
        ? null
        : () => jumpFromPanel(context, ref, thread, serverId);
    return ChatPanelCard(
      padding: EdgeInsets.zero,
      child: InkWell(
        mouseCursor: WidgetStateMouseCursor.clickable,
        onTap: jump,
        child: Padding(
          padding: EdgeInsets.fromLTRB(s.xl, s.xl, s.md, s.xl),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: s.lg,
            children: [
              ChatMessageAvatar(message: message, users: users),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: s.sm,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: ChatMessageByline(
                            message: message,
                            users: users,
                          ),
                        ),
                        if (jump != null) ChatViewInChatButton(onTap: jump),
                        if (ref.watch(chatCanPinProvider(thread)))
                          AppIconButton(
                            size: AppIconButtonSize.small,
                            icon: LucideIcons.pinOff300,
                            tooltip: l.chatUnpin,
                            onPressed: () => _unpin(context, ref),
                          ),
                      ],
                    ),
                    Padding(
                      padding: EdgeInsets.only(right: s.xs),
                      child: PinnedMessageContent(
                        thread: thread,
                        message: message,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
