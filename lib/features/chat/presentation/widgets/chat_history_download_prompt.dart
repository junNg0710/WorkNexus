import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_borders.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/value_objects/chat_history_progress.dart';
import '../providers/chat_history_download.dart';
import '../providers/chat_providers.dart';
import '../providers/chat_search_providers.dart';

/// Under the results of a search: how far the download of the chat's older
/// messages is (see `ChatSearchKeeper`), with a way to stop it and to start
/// it again once stopped or failed. Nothing while there is none to tell of.
class ChatHistoryDownloadPrompt extends ConsumerWidget {
  const ChatHistoryDownloadPrompt({super.key, required this.thread});

  final ChatThreadKey thread;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppL10n.of(context);
    final searching = ref.watch(
      chatThreadSearchProvider(thread).select((s) => s.isSearching),
    );
    final download = ref.read(chatHistoryDownloadProvider(thread).notifier);
    return switch (ref.watch(chatHistoryDownloadProvider(thread))) {
      ChatHistoryRunning(:final progress) => _Footer(
        // Back to a date, how many there are is not known.
        message: switch (progress) {
          final p? when p.total <= 0 => l.chatHistoryDownloadedCount(p.stored),
          _ => l.chatHistoryDownloading,
        },
        count: switch (progress) {
          final p? when p.total > 0 => l.chatHistoryDownloadProgress(
            p.stored,
            p.total,
          ),
          _ => '',
        },
        progress: (progress,),
        action: l.chatHistoryDownloadStopShort,
        actionTooltip: l.chatHistoryDownloadStop,
        onAction: download.cancel,
      ),
      ChatHistoryCancelled() when searching => _Footer(
        message: l.chatHistoryDownloadStopped,
        action: l.chatHistoryDownloadResume,
        onAction: download.start,
      ),
      ChatHistoryFailed() => _Footer(
        message: l.chatHistoryDownloadFailed,
        isError: true,
        action: l.retry,
        onAction: download.start,
      ),
      _ => const SizedBox.shrink(),
    };
  }
}

class _Footer extends StatelessWidget {
  const _Footer({
    required this.message,
    this.count = '',
    this.progress,
    this.isError = false,
    required this.action,
    this.actionTooltip,
    required this.onAction,
  });

  final String message;
  final String count;

  /// Set while downloading; what is in it is not known at first.
  final (ChatHistoryProgress?,)? progress;
  final bool isError;
  final String action;
  final String? actionTooltip;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = context.spacing;
    final style = context.typography.secondary.copyWith(
      color: isError ? c.error : c.textSecondary,
    );
    return Container(
      padding: EdgeInsets.fromLTRB(s.xl3, s.md, s.md, s.md),
      decoration: BoxDecoration(border: Border(top: context.hairlineSide)),
      child: Row(
        spacing: s.md,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: s.sm,
              children: [
                Row(
                  spacing: s.md,
                  children: [
                    Expanded(child: Text(message, style: style)),
                    if (count.isNotEmpty) Text(count, style: style),
                  ],
                ),
                if (progress case (final progress,))
                  LinearProgressIndicator(
                    value: progress?.fraction,
                    minHeight: s.xs,
                    borderRadius: BorderRadius.circular(s.xs),
                    color: c.accent,
                    backgroundColor: c.borderStrong,
                  ),
              ],
            ),
          ),
          Tooltip(
            message: actionTooltip ?? action,
            child: AppButton.text(
              size: AppButtonSize.small,
              onPressed: onAction,
              child: Text(action),
            ),
          ),
        ],
      ),
    );
  }
}
