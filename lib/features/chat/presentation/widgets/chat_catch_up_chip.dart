import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/chat_colors.dart';
import '../../../../core/widgets/app_icon_button.dart';
import '../../../../l10n/app_localizations.dart';
import '../providers/chat_ai_providers.dart';
import '../providers/chat_providers.dart';
import 'chat_ai_actions.dart';
import 'chat_strip_button.dart';

/// Offers an AI summary of the messages that were unread when the chat
/// opened. Gone once dismissed or once the summary is asked for, until the
/// chat is opened again.
class ChatCatchUpChip extends ConsumerWidget {
  const ChatCatchUpChip({super.key, required this.thread, required this.label});

  final ChatThreadKey thread;

  /// What fits of "Summarize 24 new"; null leaves the icon alone.
  final String? label;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppL10n.of(context);
    final chat = context.chatColors;
    final unread = ref.watch(chatUnreadOnOpenProvider(thread));
    void dismiss() {
      // The first summary waits for a check of the AI; the chip may have been
      // closed, or its chat left, by the time it starts.
      if (!context.mounted) return;
      ref.read(chatCatchUpDismissedProvider(thread).notifier).state = true;
    }

    return Container(
      height: context.sizes.controlMd,
      decoration: BoxDecoration(
        color: chat.selected,
        borderRadius: BorderRadius.circular(context.radii.md),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ChatStripButton(
            icon: LucideIcons.sparkles300,
            label: label,
            semanticLabel: l.chatSummarizeNew(unread),
            ink: chat.ink,
            onTap: () => summarizeChat(context, ref, thread, (
              unread: true,
              count: unread,
            ), onStart: dismiss),
          ),
          AppIconButton(
            icon: LucideIcons.x300,
            tooltip: l.chatAiDismiss,
            size: AppIconButtonSize.small,
            color: chat.ink,
            onPressed: dismiss,
          ),
        ],
      ),
    );
  }
}
