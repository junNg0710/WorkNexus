import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/navigation/open_storage.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../l10n/app_localizations.dart';
import '../providers/chat_providers.dart';
import '../providers/chat_storage_providers.dart';
import 'chat_labels.dart';
import 'chat_side_panel_frame.dart';
import 'chat_storage_bar.dart';

/// The info panel's storage card: how much of the chat cache limit this
/// chat's downloads take, split into photos, videos and files.
class ChatInfoStorageCard extends ConsumerWidget {
  const ChatInfoStorageCard({super.key, required this.thread});

  final ChatThreadKey thread;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final read = ref.watch(chatCacheUsageProvider);
    final usage =
        read.value?.valueOrNull ?? ref.watch(chatLastCacheUsageProvider);
    // It could not be measured: no card rather than zeros. Being measured, it
    // takes its room with the figures still blank, so nothing under it moves.
    if (usage == null && !read.isLoading) return const SizedBox.shrink();
    final chat = usage?.chats
        .where(
          (u) => u.accountId == thread.accountId && u.chatGid == thread.chatGid,
        )
        .firstOrNull;
    // A space, not nothing: a line as tall as the figures to come.
    const blank = ' ';
    String size(int bytes) => usage == null ? blank : formatFileSize(bytes);
    final c = context.colors;
    final s = context.spacing;
    final l = AppL10n.of(context);
    final kinds = chatStorageKinds(
      context,
      imageBytes: chat?.imageBytes ?? 0,
      videoBytes: chat?.videoBytes ?? 0,
      fileBytes: chat?.fileBytes ?? 0,
    );
    return ChatPanelCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l.chatStorageThisChat,
                  style: context.typography.bodyStrong.copyWith(
                    color: c.textPrimary,
                  ),
                ),
              ),
              AppButton.textNeutral(
                size: AppButtonSize.extraSmall,
                onPressed: () => ref.read(openStorageProvider)?.call(context),
                child: Text(l.chatStorageManage),
              ),
            ],
          ),
          SizedBox(height: s.md),
          Text(
            usage == null
                ? blank
                : l.chatStorageUsed(
                    formatFileSize(chat?.bytes ?? 0),
                    formatFileSize(usage.limitBytes),
                  ),
            style: context.typography.secondary.copyWith(
              color: c.textSecondary,
            ),
          ),
          SizedBox(height: s.sm),
          ChatStorageBar(
            total: usage?.limitBytes ?? 0,
            parts: [for (final k in kinds) (bytes: k.bytes, color: k.color)],
          ),
          SizedBox(height: s.lg),
          for (final k in kinds)
            Padding(
              padding: EdgeInsets.only(top: s.xs),
              child: Row(
                children: [
                  Container(
                    width: s.md,
                    height: s.md,
                    decoration: BoxDecoration(
                      color: k.color,
                      shape: BoxShape.circle,
                    ),
                  ),
                  SizedBox(width: s.md),
                  Expanded(
                    child: Text(
                      k.label,
                      style: context.typography.secondary.copyWith(
                        color: c.textPrimary,
                      ),
                    ),
                  ),
                  Text(
                    size(k.bytes),
                    style: context.typography.secondary.copyWith(
                      color: c.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
