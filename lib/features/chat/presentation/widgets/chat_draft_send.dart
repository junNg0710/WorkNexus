import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/result.dart';
import '../../../../core/settings/app_settings.dart';
import '../providers/chat_providers.dart';
import 'chat_attachments.dart';
import 'chat_snack.dart';

/// Sends what a composer holds: its [files], then its [text]. Together they
/// answer the chat's reply draft (which is then cleared): the text does when
/// there is one, else the files. A [loneEmoji] goes large, without a bubble,
/// as the official client sends it; that can't answer a message, so as a
/// reply it goes as text.
Future<void> sendChatDraft(
  BuildContext context,
  WidgetRef ref, {
  required ChatThreadKey thread,
  List<ChatAttachment> files = const [],
  String text = '',
  bool loneEmoji = false,
}) async {
  final draft = chatReplyDraftProvider(thread);
  final replyToId = ref.read(draft)?.serverId;
  ref.read(draft.notifier).state = null;
  // All read before the first wait: the chat may be closed by the time the
  // files are up, and its text must still go out.
  final controller = ref.read(chatControllerProvider);
  final markdown = ref.read(appSettingsProvider).chatSendMarkdown;
  final (:accountId, :chatGid) = thread;
  void report(Result<void> result) {
    if (result case Err(:final failure) when context.mounted) {
      showChatFailure(context, failure);
    }
  }

  for (final f in files) {
    report(
      await controller.sendFile(
        accountId,
        chatGid,
        name: f.name,
        bytes: f.bytes,
        replyToId: text.isEmpty ? replyToId : null,
      ),
    );
  }
  if (text.isEmpty) return;
  report(
    loneEmoji && replyToId == null
        ? await controller.sendLargeEmoji(accountId, chatGid, text)
        : await controller.send(
            accountId,
            chatGid,
            text,
            replyToId: replyToId,
            markdown: markdown,
          ),
  );
}
