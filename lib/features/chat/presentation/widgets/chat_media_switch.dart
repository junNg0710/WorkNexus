import 'package:flutter/material.dart';

import '../../domain/value_objects/message_content.dart';
import 'chat_image_viewer.dart';
import 'chat_video_dialog.dart';

/// Opens [media] — another photo or video of the chat — in the place of the
/// viewer [context] is in.
void switchChatViewer(
  BuildContext context, {
  required String accountId,
  required MessageContent media,
  String? chatGid,
}) {
  if (media is! ImageContent && media is! FileContent) return;
  final navigator = Navigator.of(context)..pop();
  switch (media) {
    case final ImageContent image:
      ChatImageViewer.show(
        navigator.context,
        accountId: accountId,
        images: [image],
        initialIndex: 0,
        chatGid: chatGid,
      );
    case final FileContent video:
      ChatVideoDialog.show(
        navigator.context,
        accountId: accountId,
        video: video,
        chatGid: chatGid,
      );
    default:
      break;
  }
}
