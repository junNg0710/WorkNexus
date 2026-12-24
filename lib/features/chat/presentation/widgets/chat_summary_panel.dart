import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/badges.dart';
import '../../../../core/widgets/inline_status.dart';
import '../../../../l10n/app_localizations.dart';
import '../providers/chat_ai_providers.dart';
import '../providers/chat_providers.dart';
import 'chat_ai_actions.dart';
import 'chat_side_panel_frame.dart';
import 'chat_snack.dart';
import 'chat_summary_options.dart';
import 'chat_summary_view.dart';

/// Where the AI sums the chat up: pick which messages, then read the
/// overview, key points, decisions, action items and open questions.
class ChatSummaryPanel extends ConsumerWidget {
  const ChatSummaryPanel({super.key, required this.thread});

  final ChatThreadKey thread;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.spacing;
    final l = AppL10n.of(context);
    ref.watch(chatAiPeopleProvider(thread.accountId));
    final summary = ref.watch(chatSummaryProvider(thread));
    void start() => summarizeChat(
      context,
      ref,
      thread,
      ref.read(chatSummaryScopeProvider(thread)),
    );
    return ListView(
      padding: chatPanelPadding(context),
      children: [
        switch (summary) {
          AsyncLoading() => _Summarizing(
            onCancel: () =>
                ref.read(chatSummaryProvider(thread).notifier).cancel(),
          ),
          AsyncData(:final value) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ChatSummaryView(summary: value),
              ChatSummaryOptions(thread: thread),
              SizedBox(height: s.xl),
              Wrap(
                spacing: s.md,
                runSpacing: s.md,
                children: [
                  AppButton.outlinedNeutral(
                    size: AppButtonSize.small,
                    onPressed: start,
                    child: Text(l.chatAiRegenerate),
                  ),
                  AppButton.outlinedNeutral(
                    size: AppButtonSize.small,
                    onPressed: () {
                      Clipboard.setData(
                        ClipboardData(text: chatSummaryAsText(l, value)),
                      );
                      showChatSnack(context, l.chatAiSummaryCopied);
                    },
                    child: Text(l.chatAiCopySummary),
                  ),
                ],
              ),
              SizedBox(height: s.xl),
              ChatSummaryNote(summary: value),
            ],
          ),
          _ => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ChatPanelNote(l.chatAiSummaryIntro),
              if (summary case AsyncError(:final error)) ...[
                AppInlineNote(text: l.chatAiFailed('$error'), isError: true),
                SizedBox(height: s.xl),
              ],
              ChatSummaryOptions(thread: thread),
              SizedBox(height: s.xl3),
              AppButton.filled(
                icon: LucideIcons.sparkles300,
                onPressed: start,
                child: Text(l.chatAiSummarize),
              ),
            ],
          ),
        },
      ],
    );
  }
}

/// What shows while the model writes.
class _Summarizing extends StatelessWidget {
  const _Summarizing({required this.onCancel});

  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final l = AppL10n.of(context);
    final s = context.spacing;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: s.lg,
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Text(
                  l.chatAiSummarizing,
                  style: context.typography.body.copyWith(
                    color: context.colors.textSecondary,
                  ),
                ),
              ),
            ),
            AppButton.textNeutral(
              size: AppButtonSize.small,
              onPressed: onCancel,
              child: Text(l.cancel),
            ),
          ],
        ),
        for (final width in const [1.0, 0.86, 0.62])
          FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: width,
            child: SkeletonBox(height: s.xl, radius: s.sm),
          ),
      ],
    );
  }
}
