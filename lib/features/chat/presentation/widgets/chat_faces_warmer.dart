import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_sizes.dart';
import '../../domain/entities/chat_conversation.dart';
import '../../domain/entities/chat_user.dart';
import '../providers/chat_providers.dart';
import 'chat_avatar_picture.dart';
import 'chat_info_members.dart';
import 'chat_labels.dart';

/// Draws nothing: while a group is open it reads the photos of the faces on
/// its Info tab, so they are there when the tab opens instead of popping in.
class ChatFacesWarmer extends ConsumerStatefulWidget {
  const ChatFacesWarmer({
    super.key,
    required this.thread,
    required this.chat,
    required this.users,
  });

  final ChatThreadKey thread;
  final ChatConversation chat;
  final Map<int, ChatUser> users;

  @override
  ConsumerState<ChatFacesWarmer> createState() => _ChatFacesWarmerState();
}

class _ChatFacesWarmerState extends ConsumerState<ChatFacesWarmer> {
  var _urls = const <String>[];

  @override
  Widget build(BuildContext context) {
    final faces = chatFacesOf(
      watchChatMembers(ref, widget.thread, widget.chat, widget.users),
    );
    final urls = [
      for (final id in faces)
        if (chatAvatarUrl(widget.users, id) case final url? when url.isNotEmpty)
          url,
    ];
    if (!listEquals(urls, _urls)) {
      _urls = urls;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        for (final url in urls) {
          ChatAvatarPicture.warm(context, url, context.sizes.controlSm);
        }
      });
    }
    return const SizedBox.shrink();
  }
}
