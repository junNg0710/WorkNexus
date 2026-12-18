import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/chat_colors.dart';
import '../../../../core/widgets/app_search_field.dart';
import '../providers/chat_providers.dart';
import '../providers/chat_search_providers.dart';

/// The chat search box. Its text lives in [chatSearchProvider] (the list
/// filters by it), so a box rebuilt after switching views starts from that
/// text rather than empty over a still-filtered list.
class ChatSearchField extends ConsumerStatefulWidget {
  const ChatSearchField({
    super.key,
    required this.hint,
    required this.onMove,
    required this.onSubmitted,
  });

  final String hint;

  /// ↑ (-1) / ↓ (+1): steps the highlight through the listed chats.
  final ValueChanged<int> onMove;

  /// Enter: opens the highlighted chat.
  final VoidCallback onSubmitted;

  @override
  ConsumerState<ChatSearchField> createState() => _ChatSearchFieldState();
}

class _ChatSearchFieldState extends ConsumerState<ChatSearchField> {
  late final _text = TextEditingController(text: ref.read(chatSearchProvider));
  final _focus = FocusNode(debugLabel: 'ChatSearchField');

  @override
  void dispose() {
    _focus.dispose();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // ⌘/Ctrl+F with no chat open (see findInChat).
    ref.listen(chatFindRequestProvider, (_, request) {
      if (request.inChat) return;
      _focus.requestFocus();
      _text.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _text.text.length,
      );
    });
    return AppSearchField(
      controller: _text,
      focusNode: _focus,
      hint: widget.hint,
      onChanged: _search,
      onMove: widget.onMove,
      onSubmitted: (_) => widget.onSubmitted(),
      fillColor: context.chatColors.inset,
      outlined: false,
    );
  }

  void _search(String text) {
    ref.read(chatSearchProvider.notifier).state = text;
    // The list changes under it: start picking from the top again.
    ref.read(chatSearchHighlightProvider.notifier).state = null;
  }
}
