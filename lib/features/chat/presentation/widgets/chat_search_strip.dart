import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_icon_button.dart';
import '../../../../l10n/app_localizations.dart';
import '../providers/chat_providers.dart';
import '../providers/chat_search_providers.dart';
import 'chat_search_actions.dart';
import 'chat_search_panel.dart';
import 'chat_search_status.dart';
import 'chat_strip_frame.dart';

/// A search going on while its results are out of sight: the way back to
/// them, what is searched for and where it stands, and steps to the result
/// before and after.
class ChatSearchStrip extends ConsumerStatefulWidget {
  const ChatSearchStrip({super.key, required this.thread});

  final ChatThreadKey thread;

  @override
  ConsumerState<ChatSearchStrip> createState() => _ChatSearchStripState();
}

class _ChatSearchStripState extends ConsumerState<ChatSearchStrip> {
  final _keys = FocusNode(debugLabel: 'ChatSearchStrip', skipTraversal: true);

  @override
  void initState() {
    super.initState();
    if (!ref.read(chatThreadSearchProvider(widget.thread)).isListAway) return;
    // The results slide out with the field the user was in, after which the
    // focus would go back to the chat's input: the Enter for the next result
    // would send what is written there. Someone writing there keeps it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final inResults = FocusManager.instance.primaryFocus?.context
          ?.findAncestorWidgetOfExactType<ChatSearchPanel>();
      if (mounted && inResults != null) _keys.requestFocus();
    });
  }

  @override
  void dispose() {
    _keys.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final thread = widget.thread;
    final s = context.spacing;
    final l = AppL10n.of(context);
    final query = ref.watch(
      chatThreadSearchProvider(thread).select((s) => s.query.trim()),
    );
    final found = ref.watch(
      chatThreadSearchMatchesProvider(
        thread,
      ).select((r) => r.value?.messages.isNotEmpty ?? false),
    );
    return ChatSearchKeys(
      thread: thread,
      focusNode: _keys,
      child: ChatStripFrame(
        child: Row(
          spacing: s.xs,
          children: [
            Tooltip(
              message: l.chatSearchBack,
              child: AppButton.text(
                size: AppButtonSize.small,
                icon: LucideIcons.chevronLeft300,
                onPressed: () {
                  ref.read(openReplyThreadProvider(thread).notifier).state =
                      null;
                  ref
                      .read(chatThreadSearchProvider(thread).notifier)
                      .showList(shown: true);
                },
                child: Text(l.chatSearchResults),
              ),
            ),
            Expanded(
              child: Text(
                query.isEmpty ? '' : '“$query”',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.typography.body.copyWith(
                  color: context.colors.textSecondary,
                ),
              ),
            ),
            ChatSearchStatus(thread: thread),
            AppIconButton(
              icon: LucideIcons.chevronUp300,
              tooltip: l.chatSearchOlder,
              size: AppIconButtonSize.small,
              onPressed: found ? () => stepSearch(ref, thread, 1) : null,
            ),
            AppIconButton(
              icon: LucideIcons.chevronDown300,
              tooltip: l.chatSearchNewer,
              size: AppIconButtonSize.small,
              onPressed: found ? () => stepSearch(ref, thread, -1) : null,
            ),
            AppIconButton(
              icon: LucideIcons.x300,
              tooltip: l.chatSearchClose,
              size: AppIconButtonSize.small,
              onPressed: () => closeChatSearch(context, ref, thread),
            ),
          ],
        ),
      ),
    );
  }
}
