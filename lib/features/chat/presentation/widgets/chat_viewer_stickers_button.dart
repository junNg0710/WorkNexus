import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../l10n/app_localizations.dart';
import '../providers/chat_media_stickers_providers.dart';
import 'chat_media_stickers_switch.dart';
import 'chat_media_viewer_bar.dart';

/// The image viewer's "Show stickers": browses the chat's stickers along with
/// its photos (previous/next and the strip below), lit while they show. The
/// same choice as the switch in "Files & media", for every chat.
class ChatViewerStickersButton extends ConsumerWidget {
  const ChatViewerStickersButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shown = ref.watch(chatMediaShowsStickersProvider);
    final on = shown.value ?? false;
    return ChatViewerButton(
      icon: LucideIcons.smile300,
      tooltip: AppL10n.of(context).chatMediaShowStickers,
      selected: on,
      // Disabled until the saved choice is known.
      onPressed: shown.hasValue || shown.hasError
          ? () => setChatMediaStickersShown(context, ref, !on)
          : null,
    );
  }
}
