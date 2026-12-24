import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/chat_colors.dart';
import '../../../../core/widgets/app_search_field.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/entities/chat_user.dart';
import '../providers/chat_providers.dart';
import '../providers/chat_search_providers.dart';
import 'chat_history_download_prompt.dart';
import 'chat_search_actions.dart';
import 'chat_search_period_button.dart';
import 'chat_search_results.dart';
import 'chat_search_status.dart';
import 'chat_side_panel_frame.dart';
import 'chat_text_scale.dart';

/// Searches a chat, in the side panel's place: what to look for and how far
/// back, then every message found. Typing only lists them; going to one is
/// up to the user (see [ChatSearchKeys] for the keys).
class ChatSearchPanel extends ConsumerStatefulWidget {
  const ChatSearchPanel({super.key, required this.thread, required this.users});

  final ChatThreadKey thread;
  final Map<int, ChatUser> users;

  @override
  ConsumerState<ChatSearchPanel> createState() => _ChatSearchPanelState();
}

class _ChatSearchPanelState extends ConsumerState<ChatSearchPanel> {
  late final _text = TextEditingController(
    text: ref.read(chatThreadSearchProvider(widget.thread)).query,
  );

  final _focus = FocusNode(debugLabel: 'ChatSearchPanel');

  @override
  void initState() {
    super.initState();
    _takeFocus();
  }

  /// Asked for, not autofocus, which leaves it where it is: in the chat's
  /// input, or on the button the results were brought back with.
  void _takeFocus() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) _focus.requestFocus();
  });

  @override
  void dispose() {
    _focus.dispose();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.spacing;
    final l = AppL10n.of(context);
    final thread = widget.thread;
    // Opened again while it was still sliding out: a new search.
    ref.listen(chatThreadSearchProvider(thread).select((s) => s.isOpen), (
      _,
      open,
    ) {
      if (!open) return;
      _text.clear();
      _takeFocus();
    });
    // ⌘/Ctrl+F again: back to the field, ready for other words.
    ref.listen(chatFindRequestProvider, (_, request) {
      if (!request.inChat) return;
      _text.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _text.text.length,
      );
      _takeFocus();
    });
    // A click on a result is no reason to leave the field: the keys go on
    // stepping from there.
    return TextFieldTapRegion(
      child: ChatSidePanelFrame(
        header: ChatSearchKeys(
          thread: thread,
          field: _text,
          child: AppSearchField(
            controller: _text,
            hint: l.chatSearchInChat,
            focusNode: _focus,
            clearable: false,
            height: context.sizes.controlLg,
            fillColor: context.chatColors.inset,
            onChanged: ref
                .read(chatThreadSearchProvider(thread).notifier)
                .search,
          ),
        ),
        closeTooltip: l.chatSearchClose,
        onClose: () => closeChatSearch(context, ref, thread),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(s.xl4, 0, s.xl, s.xs),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: context.sizes.controlMd),
                child: Row(
                  spacing: s.md,
                  children: [
                    Expanded(child: ChatSearchStatus(thread: thread)),
                    ChatSearchPeriodButton(accountId: thread.accountId),
                  ],
                ),
              ),
            ),
            Expanded(
              child: ChatTextScale(
                child: ChatSearchResultList(
                  thread: thread,
                  users: widget.users,
                ),
              ),
            ),
            ChatHistoryDownloadPrompt(thread: thread),
          ],
        ),
      ),
    );
  }
}
