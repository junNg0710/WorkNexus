import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/widgets/privacy_mask.dart';
import '../../domain/value_objects/chat_privacy_part.dart';
import '../../domain/value_objects/message_content.dart';
import '../providers/chat_privacy_providers.dart';
import '../providers/chat_providers.dart';
import '../providers/chat_shared_attachments_providers.dart';
import 'chat_labels.dart';
import 'chat_media_strip.dart';
import 'chat_panels.dart';
import 'chat_shared_files.dart';

/// Where a photo or video shown in a viewer came from: who sent it and when,
/// and the way back to its message.
typedef ChatMediaSource = ({String title, VoidCallback? viewInChat});

/// The source of [item] in [thread]; null when its message is not known.
ChatMediaSource? watchChatMediaSource(
  BuildContext context,
  WidgetRef ref, {
  required ChatThreadKey? thread,
  required MessageContent item,
}) {
  if (thread == null) return null;
  final all =
      ref.watch(chatSharedAttachmentsProvider(thread)).value ?? const [];
  final media = splitChatAttachments(all).media;
  final at = indexOfChatMedia([for (final m in media) m.content], item);
  if (at < 0) return null;
  final message = media[at];
  final users = ref.watch(chatUsersProvider(thread.accountId)).value;
  final hidden = ref.watch(chatPrivacyHiddenProvider(ChatPrivacyPart.identity));
  final name = hidden
      ? kPrivacyMaskText
      : chatUserName(context, users ?? const {}, message.senderId);
  final id = message.serverId;
  return (
    title: '$name, ${chatWhen(context, message.sentAt)}',
    viewInChat: id == null
        ? null
        : () {
            jumpToChatMessage(ref, thread, id);
            Navigator.of(context).pop();
          },
  );
}
