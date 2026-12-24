import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/entities/chat_user.dart';
import '../providers/chat_providers.dart';
import 'chat_panels.dart';
import 'chat_strip_button.dart';
import 'chat_strip_frame.dart';
import 'chat_strip_pin.dart';

/// Under the chat's header: its pinned messages, one at a time. Not there
/// when there are none.
class ChatStrip extends ConsumerWidget {
  const ChatStrip({
    super.key,
    required this.thread,
    required this.pinnedIds,
    required this.users,
  });

  final ChatThreadKey thread;

  /// Oldest pin first, as the server lists them.
  final List<int> pinnedIds;
  final Map<int, ChatUser> users;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (pinnedIds.isEmpty) return const SizedBox.shrink();
    final l = AppL10n.of(context);
    return ChatStripFrame(
      child: Row(
        spacing: context.spacing.sm,
        children: [
          Expanded(
            child: ChatStripPin(
              thread: thread,
              pinnedIds: pinnedIds.reversed.toList(),
              users: users,
            ),
          ),
          ChatStripButton(
            label: pinnedIds.length > 1
                ? l.chatPinsCount(pinnedIds.length)
                : l.chatPinDetails,
            onTap: () => openChatSidePanel(ref, thread, ChatSidePanel.pinned),
          ),
        ],
      ),
    );
  }
}
