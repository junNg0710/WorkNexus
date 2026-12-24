import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/settings/app_settings.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/util/dropped_files.dart';
import '../../../../l10n/app_localizations.dart';
import '../providers/chat_providers.dart';
import 'chat_ai_compose_button.dart';
import 'chat_attach_button.dart';
import 'chat_attachments.dart';
import 'chat_composer_controller.dart';
import 'chat_composer_send_button.dart';
import 'chat_composer_tool_button.dart';
import 'chat_emoji_picker.dart';

/// The composer's tool row, under the input: attach (files, a video, code),
/// images, mention someone, emoji and stickers, the Markdown switch, the AI
/// tools and, at the far end, send.
class ChatComposerTools extends StatelessWidget {
  const ChatComposerTools({
    super.key,
    required this.thread,
    required this.text,
    required this.focus,
    required this.onStage,
    required this.onMention,
    required this.onSend,
    required this.onLike,
  });

  final ChatThreadKey thread;

  /// The input and its focus, for inserting emoji at the cursor.
  final ChatComposerController text;
  final FocusNode focus;

  /// Takes picked files to wait in the composer.
  final ValueChanged<List<DroppedFile>> onStage;
  final VoidCallback onMention;
  final VoidCallback onSend;
  final VoidCallback onLike;

  @override
  Widget build(BuildContext context) {
    final l = AppL10n.of(context);
    final s = context.spacing;
    return Padding(
      padding: EdgeInsets.fromLTRB(s.md, s.xxs, s.md, s.md),
      child: Row(
        spacing: s.xxs,
        children: [
          ChatAttachButton(thread: thread, onStage: onStage),
          ChatComposerToolButton(
            icon: LucideIcons.image300,
            tooltip: l.chatSendImage,
            onPressed: () async =>
                onStage(await pickChatAttachments(imagesOnly: true)),
          ),
          ChatComposerToolButton(
            icon: LucideIcons.atSign300,
            tooltip: l.chatMention,
            onPressed: onMention,
          ),
          ChatEmojiButton(thread: thread, text: text, focus: focus),
          const _MarkdownToggle(),
          ChatAiComposeButton(thread: thread, text: text, focus: focus),
          const Spacer(),
          ChatComposerSendButton(
            thread: thread,
            text: text,
            onSend: onSend,
            onLike: onLike,
          ),
        ],
      ),
    );
  }
}

/// Turns "send as Markdown" on and off (remembered in settings).
class _MarkdownToggle extends ConsumerWidget {
  const _MarkdownToggle();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final on = ref.watch(appSettingsProvider.select((s) => s.chatSendMarkdown));
    final l = AppL10n.of(context);
    return ChatComposerToolButton(
      icon: LucideIcons.aLargeSmall300,
      tooltip: on ? l.chatMarkdownOn : l.chatMarkdownOff,
      selected: on,
      onPressed: () =>
          ref.read(appSettingsProvider.notifier).setChatSendMarkdown(!on),
    );
  }
}
