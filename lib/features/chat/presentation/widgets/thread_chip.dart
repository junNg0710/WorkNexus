import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/chat_colors.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/entities/chat_user.dart';
import '../../domain/usecases/build_reply_thread.dart';
import 'chat_labels.dart';

/// Under a thread's root message: how many replies it has; pointing at it
/// says who replied and when last. Opens the thread.
class ThreadChip extends StatelessWidget {
  const ThreadChip({
    super.key,
    required this.summary,
    required this.users,
    required this.onTap,
  });

  final ThreadSummary summary;
  final Map<int, ChatUser> users;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = context.spacing;
    final ink = context.chatColors.ink;
    final names = [
      for (final id in summary.replierIds) chatUserName(context, users, id),
    ].join(', ');
    return Tooltip(
      message: '$names · ${chatListTime(context, summary.lastReplyAt)}',
      child: Material(
        color: c.card,
        shape: StadiumBorder(side: BorderSide(color: c.border)),
        child: InkWell(
          mouseCursor: WidgetStateMouseCursor.clickable,
          onTap: onTap,
          customBorder: const StadiumBorder(),
          child: SizedBox(
            height: context.sizes.chatChip,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: s.lg),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: s.sm,
                children: [
                  Icon(
                    LucideIcons.messagesSquare300,
                    size: context.sizes.iconSm,
                    color: ink,
                  ),
                  Text(
                    AppL10n.of(context).chatReplies(summary.count),
                    style: context.typography.secondary.copyWith(
                      color: ink,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
