import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_state_view.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/entities/chat_message.dart';
import '../../domain/entities/chat_user.dart';
import '../../domain/value_objects/chat_search_period.dart';
import '../providers/chat_history_download.dart';
import '../providers/chat_providers.dart';
import '../providers/chat_search_providers.dart';
import 'chat_labels.dart';
import 'chat_search_actions.dart';
import 'chat_search_period_button.dart';
import 'chat_search_result_row.dart';
import 'chat_side_panel_frame.dart';
import 'list_row_reveal.dart';

/// Every message a search of the chat found, newest first under their days,
/// a page at a time. The one gone to last is marked, and kept in view as the
/// user steps through them or comes back to the list.
class ChatSearchResultList extends ConsumerStatefulWidget {
  const ChatSearchResultList({
    super.key,
    required this.thread,
    required this.users,
  });

  final ChatThreadKey thread;
  final Map<int, ChatUser> users;

  @override
  ConsumerState<ChatSearchResultList> createState() =>
      _ChatSearchResultListState();
}

class _ChatSearchResultListState extends ConsumerState<ChatSearchResultList> {
  final _scroll = ScrollController();

  /// Days and the messages found on them, as listed.
  List<Object> _rows = const [];

  @override
  void initState() {
    super.initState();
    _revealPicked();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Once the list is laid out with what it shows now.
  void _revealPicked() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final gid = ref.read(chatThreadSearchProvider(widget.thread)).picked;
      final at = _rows.indexWhere((r) => r is ChatMessage && r.gid == gid);
      // Room for the day over it.
      if (at >= 0) {
        revealListRow(_scroll, at, margin: context.sizes.controlMd);
      }
    });
  }

  static List<Object> _underDays(List<ChatMessage> found) {
    final rows = <Object>[];
    DateTime? day;
    for (final message in found) {
      final on = DateUtils.dateOnly(message.sentAt);
      if (on != day) rows.add(day = on);
      rows.add(message);
    }
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    final s = context.spacing;
    final l = AppL10n.of(context);
    final thread = widget.thread;
    final provider = chatThreadSearchProvider(thread);
    ref
      ..listen(provider.select((s) => s.picked), (_, picked) {
        if (picked != null) _revealPicked();
      })
      ..listen(provider.select((s) => s.query), (_, _) {
        if (_scroll.hasClients) _scroll.jumpTo(0);
      });
    final (searching, picked) = ref.watch(
      provider.select((s) => (s.isSearching, s.picked)),
    );
    if (!searching) {
      return AppStateView.empty(
        compact: true,
        icon: LucideIcons.search300,
        title: l.chatSearchStart,
        message: l.chatSearchStartHint,
      );
    }
    final matches = ref.watch(chatThreadSearchMatchesProvider(thread));
    final failed = matches.hasError;
    // After a failure it still has what was found before, for other words.
    final results = failed ? null : matches.value;
    if (results == null) {
      return failed
          ? AppStateView.error(
              compact: true,
              title: l.chatSearchFailed,
              onRetry: () =>
                  ref.invalidate(chatThreadSearchMatchesProvider(thread)),
            )
          : const SizedBox.shrink();
    }
    if (results.messages.isEmpty) return _NothingFound(thread: thread);
    final words = ref.watch(chatSearchWordsProvider(thread));
    final rows = _rows = _underDays(results.messages);
    final index = {
      for (final (i, row) in rows.indexed)
        if (row is ChatMessage) row.gid: i,
    };
    return CustomScrollView(
      controller: _scroll,
      slivers: [
        SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: s.md),
          sliver: SliverList.builder(
            itemCount: rows.length,
            findChildIndexCallback: (key) =>
                key is ValueKey<String> ? index[key.value] : null,
            itemBuilder: (context, i) => switch (rows[i]) {
              final ChatMessage message => ChatSearchResultRow(
                key: ValueKey(message.gid),
                message: message,
                users: widget.users,
                words: words,
                picked: message.gid == picked,
                onTap: () => openSearchResult(context, ref, thread, message),
              ),
              final day => Padding(
                padding: EdgeInsets.fromLTRB(s.md, s.lg, s.md, 0),
                child: ChatPanelHeading(
                  chatDayLabel(context, day as DateTime),
                  quiet: true,
                ),
              ),
            },
          ),
        ),
        SliverToBoxAdapter(
          child: _End(thread: thread, hasMore: results.hasMore),
        ),
      ],
    );
  }
}

/// Under the last result: more of them, or that there are none.
class _End extends ConsumerWidget {
  const _End({required this.thread, required this.hasMore});

  final ChatThreadKey thread;
  final bool hasMore;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.spacing;
    final l = AppL10n.of(context);
    // Older ones may still come: in on their way, or once asked for again.
    final all = switch (ref.watch(chatHistoryDownloadProvider(thread))) {
      ChatHistoryIdle() || ChatHistoryDone() => true,
      _ => false,
    };
    return Padding(
      padding: EdgeInsets.fromLTRB(s.md, s.xl, s.md, s.xl3),
      child: Center(
        child: hasMore
            ? AppButton.outlinedNeutral(
                size: AppButtonSize.small,
                onPressed: ref
                    .read(chatThreadSearchProvider(thread).notifier)
                    .loadMore,
                child: Text(l.pagedLoadMore),
              )
            : all
            ? Text(
                l.chatSearchEnd,
                style: context.typography.secondary.copyWith(
                  color: context.colors.textSecondary,
                ),
              )
            : null,
      ),
    );
  }
}

class _NothingFound extends ConsumerWidget {
  const _NothingFound({required this.thread});

  final ChatThreadKey thread;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppL10n.of(context);
    final period = ref.watch(chatSearchPeriodProvider(thread.accountId));
    final coming =
        ref.watch(chatHistoryDownloadProvider(thread)) is ChatHistoryRunning;
    final always = period == ChatSearchPeriod.all;
    return AppStateView.empty(
      compact: true,
      icon: LucideIcons.searchX300,
      title: l.chatSearchNothing(
        ref.watch(
          chatThreadSearchProvider(thread).select((s) => s.query.trim()),
        ),
      ),
      message: coming
          ? l.chatSearchNothingYet
          : always
          ? l.chatSearchNothingHint
          : l.chatSearchNothingInPeriod(chatSearchPeriodLabel(l, period)),
      action: always
          ? null
          : AppButton.outlinedNeutral(
              size: AppButtonSize.small,
              onPressed: () =>
                  ref
                      .read(chatSearchPeriodProvider(thread.accountId).notifier)
                      .state = ChatSearchPeriod
                      .all,
              child: Text(l.chatSearchAnyTime),
            ),
    );
  }
}
