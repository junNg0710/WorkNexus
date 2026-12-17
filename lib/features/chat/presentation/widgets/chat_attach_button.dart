import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/error/result.dart';
import '../../../../core/util/dropped_files.dart';
import '../../../../core/widgets/app_context_menu.dart';
import '../../../../l10n/app_localizations.dart';
import '../providers/chat_providers.dart';
import 'chat_attachments.dart';
import 'chat_composer_tool_button.dart';
import 'chat_snack.dart';
import 'send_code_dialog.dart';

/// The composer's "+": picks files or a video, which then wait in the
/// composer, or asks for a code snippet and sends it.
class ChatAttachButton extends ConsumerWidget {
  const ChatAttachButton({
    super.key,
    required this.thread,
    required this.onStage,
  });

  final ChatThreadKey thread;
  final ValueChanged<List<DroppedFile>> onStage;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Builder(
    builder: (anchor) => ChatComposerToolButton(
      icon: LucideIcons.plus300,
      tooltip: AppL10n.of(context).chatAttachMenu,
      onPressed: () => _open(anchor, ref),
    ),
  );

  Future<void> _open(BuildContext anchor, WidgetRef ref) async {
    final l = AppL10n.of(anchor);
    final box = anchor.findRenderObject() as RenderBox?;
    final picked = await showAppContextMenu(
      anchor,
      at: box?.localToGlobal(Offset.zero) ?? Offset.zero,
      entries: [
        AppMenuEntry(icon: LucideIcons.paperclip300, label: l.chatFiles),
        AppMenuEntry(icon: LucideIcons.film300, label: l.chatVideo),
        AppMenuEntry(icon: LucideIcons.codeXml300, label: l.chatCode),
      ],
    );
    if (!anchor.mounted) return;
    switch (picked) {
      case 0:
        onStage(await pickChatAttachments());
      case 1:
        onStage(await pickChatAttachments(videosOnly: true));
      case 2:
        await _sendCode(anchor, ref);
    }
  }

  /// Like a text message, the snippet answers the chat's reply draft (which
  /// is then cleared).
  Future<void> _sendCode(BuildContext context, WidgetRef ref) async {
    final code = await SendCodeDialog.show(context);
    if (code == null || !context.mounted) return;
    final draft = chatReplyDraftProvider(thread);
    final replyToId = ref.read(draft)?.serverId;
    ref.read(draft.notifier).state = null;
    final result = await ref
        .read(chatControllerProvider)
        .sendCode(
          thread.accountId,
          thread.chatGid,
          code: code.code,
          language: code.language,
          name: code.name,
          replyToId: replyToId,
        );
    if (result case Err(:final failure)) {
      if (context.mounted) showChatFailure(context, failure);
    }
  }
}
