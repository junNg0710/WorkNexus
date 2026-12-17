import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../l10n/app_localizations.dart';
import '../providers/chat_history_download.dart';
import '../providers/chat_providers.dart';
import '../providers/chat_search_providers.dart';

/// Where the search of a chat stands: how many messages were found ("15
/// results"), or which of them was gone to last ("3 of 15").
class ChatSearchStatus extends ConsumerWidget {
  const ChatSearchStatus({super.key, required this.thread});

  final ChatThreadKey thread;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l = AppL10n.of(context);
    final search = ref.watch(chatThreadSearchProvider(thread));
    if (!search.isSearching) return const SizedBox.shrink();
    final matches = ref.watch(chatThreadSearchMatchesProvider(thread));
    final results = matches.value;
    if (results == null && matches.isLoading) {
      return Align(
        alignment: AlignmentDirectional.centerStart,
        child: SizedBox.square(
          dimension: context.sizes.iconXs,
          child: CircularProgressIndicator(strokeWidth: 1.5, color: c.accent),
        ),
      );
    }
    final failed = matches.hasError || results == null;
    final count = results?.messages.length ?? 0;
    final at =
        results?.messages.indexWhere((m) => m.gid == search.picked) ?? -1;
    final more = results?.hasMore ?? false;
    final coming =
        ref.watch(chatHistoryDownloadProvider(thread)) is ChatHistoryRunning;
    return Semantics(
      liveRegion: true,
      child: Text(
        failed
            ? l.chatSearchFailed
            : count == 0
            ? l.chatSearchNoMatches
            : at >= 0
            ? more
                  ? l.chatSearchMatchesMore(at + 1, count)
                  : l.chatSearchMatches(at + 1, count)
            : more
            ? l.chatSearchCountMore(count)
            : coming
            ? l.chatSearchCountSoFar(count)
            : l.chatSearchCount(count),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: context.typography.secondary.copyWith(
          fontWeight: FontWeight.w600,
          color: failed ? c.error : c.textSecondary,
        ),
      ),
    );
  }
}
