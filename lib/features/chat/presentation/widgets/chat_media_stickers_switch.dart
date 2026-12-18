import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/result.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/quick_settings_parts.dart';
import '../../../../l10n/app_localizations.dart';
import '../providers/chat_media_stickers_providers.dart';
import 'chat_snack.dart';

/// "Show stickers" over a chat's photos and videos: lists the stickers sent
/// in it among them, in every chat.
class ChatMediaStickersSwitch extends ConsumerWidget {
  const ChatMediaStickersSwitch({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppL10n.of(context);
    final s = context.spacing;
    final shown = ref.watch(chatMediaShowsStickersProvider);
    return QuickSettingsSwitchField(
      label: l.chatMediaShowStickers,
      hint: l.chatMediaShowStickersHint,
      value: shown.value ?? false,
      // Greyed until the saved choice is known.
      onChanged: shown.hasValue || shown.hasError
          ? (on) => setChatMediaStickersShown(context, ref, on)
          : null,
      padding: EdgeInsets.symmetric(horizontal: s.xl, vertical: s.md),
    );
  }
}

/// Shows or hides stickers among chats' photos and videos (in "Files &
/// media" and the viewers alike) and reports a failed save; the choice still
/// holds until the app closes.
Future<void> setChatMediaStickersShown(
  BuildContext context,
  WidgetRef ref,
  bool shown,
) async {
  final result = await ref
      .read(chatMediaShowsStickersProvider.notifier)
      .setShown(shown);
  if (result case Err(:final failure) when context.mounted) {
    showChatFailure(context, failure);
  }
}
