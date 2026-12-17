import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_segmented_tabs.dart';
import '../../../../core/widgets/translation_language_control.dart';
import '../../../../l10n/app_localizations.dart';
import '../providers/chat_ai_providers.dart';
import '../providers/chat_providers.dart';
import 'chat_ai_actions.dart';

/// The latest-message counts offered besides the unread ones.
const _kLatestCounts = [50, 100, 200];

/// What a summary covers (the unread messages, or the latest 50 / 100 / 200)
/// and the language it is written in.
class ChatSummaryOptions extends ConsumerWidget {
  const ChatSummaryOptions({super.key, required this.thread});

  final ChatThreadKey thread;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.spacing;
    final l = AppL10n.of(context);
    final scope = ref.watch(chatSummaryScopeProvider(thread));
    final unread = ref.watch(chatUnreadOnOpenProvider(thread));
    final summary = ref.watch(chatSummaryProvider(thread));
    void pick(ChatSummaryScope next) =>
        ref.read(chatSummaryScopeProvider(thread).notifier).state = next;
    final label = context.typography.bodySm.copyWith(
      color: context.colors.textSecondary,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l.chatAiScopeLabel, style: label),
        SizedBox(height: s.sm),
        AppSegmentedTabs(
          tabs: [
            if (unread > 0)
              AppSegmentedTab(
                label: l.chatAiScopeUnread,
                count: unread,
                active: scope.unread,
                onTap: () => pick((unread: true, count: unread)),
              ),
            for (final count in _kLatestCounts)
              AppSegmentedTab(
                label: '$count',
                active: !scope.unread && scope.count == count,
                onTap: () => pick((unread: false, count: count)),
              ),
          ],
        ),
        SizedBox(height: s.lg),
        Row(
          children: [
            Expanded(child: Text(l.chatAiSummaryLanguage, style: label)),
            TranslationLanguageControl(
              value: chatSummaryLanguageCode(context, ref),
              tooltip: l.chatAiSummaryLanguage,
              onChanged: (code) {
                ref.read(chatSummaryLanguageProvider.notifier).state = code;
                // A summary on screen is written again in the new language;
                // before one, the pick waits for Summarize.
                if (summary?.hasValue ?? false) {
                  summarizeChat(context, ref, thread, scope);
                }
              },
            ),
          ],
        ),
      ],
    );
  }
}
