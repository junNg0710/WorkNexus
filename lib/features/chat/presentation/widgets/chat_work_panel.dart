import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_state_view.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/usecases/list_chat_work.dart';
import '../../domain/usecases/seek_older_shared.dart';
import '../providers/chat_older_providers.dart';
import '../providers/chat_providers.dart';
import '../providers/chat_work_providers.dart';
import 'chat_panels.dart';
import 'chat_period_list.dart';
import 'chat_privacy_mask.dart';
import 'chat_segmented_switch.dart';
import 'chat_side_panel_frame.dart';
import 'ticket_flow_card.dart';

/// The tasks, bugs and merge requests the chat's messages link, one kind at a
/// time and the one mentioned last first, as the same live cards the messages
/// carry. Built as they scroll in: each one asks its provider for where it
/// stands.
class ChatWorkPanel extends ConsumerWidget {
  const ChatWorkPanel({super.key, required this.thread});

  final ChatThreadKey thread;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppL10n.of(context);
    final side = chatPanelPadding(context);
    final read = ref.watch(chatWorkLinksProvider(thread));
    final links = read.value;
    final picked = ref.watch(chatWorkKindProvider(thread));
    if (links == null) {
      return read.hasError
          ? AppStateView.error(
              compact: true,
              onRetry: () => ref.invalidate(chatLinkMessagesProvider(thread)),
            )
          : const AppStateView.loading(compact: true);
    }
    final more = ref.watch(chatHasOlderProvider(thread));
    final kind = picked ?? ChatWorkKind.task;
    final shown = [
      for (final link in links)
        if (link.kind == kind) link,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            side.left,
            0,
            side.right,
            context.spacing.xl,
          ),
          child: ChatSegmentedSwitch(
            labels: [for (final k in ChatWorkKind.values) _label(l, k)],
            selected: kind.index,
            onPick: (i) => ref
                .read(chatWorkKindProvider(thread).notifier)
                .pick(ChatWorkKind.values[i]),
          ),
        ),
        Expanded(
          child: ChatPeriodList<ChatWorkLink>(
            // Another kind starts at its top.
            key: ValueKey(kind),
            thread: thread,
            // Any kind while there is none yet: the first found is shown.
            wanted: SharedWork(picked),
            items: shown,
            at: (link) => link.at,
            none: more
                ? l.chatWorkNoneLoaded(kind.name)
                : links.isEmpty
                ? l.chatWorkEmpty
                : l.chatWorkNoneHere(kind.name),
            rows: (items) => [
              for (final link in items)
                (_) => _WorkCard(
                  key: ValueKey(link.url),
                  thread: thread,
                  link: link,
                ),
            ],
          ),
        ),
      ],
    );
  }

  static String _label(AppL10n l, ChatWorkKind kind) => switch (kind) {
    ChatWorkKind.task => l.chatWorkTasks,
    ChatWorkKind.bug => l.chatWorkBugs,
    ChatWorkKind.mergeRequest => l.chatWorkMergeRequests,
  };
}

class _WorkCard extends ConsumerWidget {
  const _WorkCard({super.key, required this.thread, required this.link});

  final ChatThreadKey thread;
  final ChatWorkLink link;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Padding(
    padding: EdgeInsets.only(bottom: context.spacing.lg),
    child: ChatPrivacyFade(
      child: TicketFlowCard(
        url: link.url,
        thread: thread,
        onViewInChat: switch (link.messageId) {
          final id? => () => jumpFromPanel(context, ref, thread, id),
          null => null,
        },
      ),
    ),
  );
}
