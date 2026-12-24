import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/chat_colors.dart';
import '../../../../l10n/app_localizations.dart';
import '../providers/chat_providers.dart';
import '../providers/chat_staged_files_provider.dart';
import 'chat_composer_controller.dart';

/// The end of the composer's tools: a like while there is nothing to send;
/// with text or files waiting it becomes the send button. Rebuilt only when
/// the input turns empty or not, not on every key.
class ChatComposerSendButton extends ConsumerStatefulWidget {
  const ChatComposerSendButton({
    super.key,
    required this.thread,
    required this.text,
    required this.onSend,
    required this.onLike,
  });

  final ChatThreadKey thread;
  final ChatComposerController text;
  final VoidCallback onSend;
  final VoidCallback onLike;

  @override
  ConsumerState<ChatComposerSendButton> createState() =>
      _ChatComposerSendButtonState();
}

class _ChatComposerSendButtonState
    extends ConsumerState<ChatComposerSendButton> {
  late bool _typed = !widget.text.isBlank;

  @override
  void initState() {
    super.initState();
    widget.text.addListener(_changed);
  }

  @override
  void didUpdateWidget(ChatComposerSendButton old) {
    super.didUpdateWidget(old);
    if (old.text == widget.text) return;
    old.text.removeListener(_changed);
    widget.text.addListener(_changed);
    _changed();
  }

  @override
  void dispose() {
    widget.text.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    final typed = !widget.text.isBlank;
    if (typed != _typed) setState(() => _typed = typed);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppL10n.of(context);
    final chat = context.chatColors;
    final ready =
        _typed ||
        ref.watch(
          chatStagedFilesProvider(
            widget.thread,
          ).select((files) => files.isNotEmpty),
        );
    return IconButton(
      tooltip: ready ? '${l.chatSend} · ${l.chatSendHint}' : l.chatSendLike,
      onPressed: ready ? widget.onSend : widget.onLike,
      iconSize: context.sizes.chatToolIcon,
      padding: EdgeInsets.zero,
      constraints: BoxConstraints.tight(Size.square(context.sizes.chatSend)),
      mouseCursor: WidgetStateMouseCursor.clickable,
      style: IconButton.styleFrom(
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        backgroundColor: ready ? chat.fill : chat.inset,
        foregroundColor: ready ? chat.onFill : context.colors.textSecondary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(context.radii.card),
        ),
      ),
      icon: Icon(ready ? LucideIcons.send300 : LucideIcons.thumbsUp300),
    );
  }
}
