import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/result.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/hover_surface.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/entities/chat_message.dart';
import '../../domain/value_objects/message_content.dart';
import '../providers/chat_providers.dart';
import 'chat_snack.dart';

/// Under a message that has not been sent: that it is on its way, or that it
/// failed with a way to send it again. A pill, as it stands on the
/// wallpaper.
class MessageSendState extends ConsumerWidget {
  const MessageSendState({
    super.key,
    required this.accountId,
    required this.message,
  });

  final String accountId;
  final ChatMessage message;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final s = context.spacing;
    final l = AppL10n.of(context);
    final failed = message.sendState == SendState.failed;
    final uploading = switch (message.content) {
      FileContent(fileId: 0) || ImageContent(fileId: 0) => true,
      _ => false,
    };
    final text = context.typography.bodySmStrong.copyWith(
      color: failed ? c.error : c.textSecondary,
    );
    return Semantics(
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(context.radii.pill),
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: s.lg, vertical: s.xxs),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                failed
                    ? l.chatNotSent
                    : uploading
                    ? l.chatUploading
                    : l.chatSending,
                style: text,
              ),
              if (failed) ...[
                SizedBox(width: s.md),
                HoverSurface(
                  onTap: () => _retry(context, ref),
                  tintOnHover: false,
                  borderRadius: BorderRadius.circular(context.radii.xs),
                  child: Text(
                    l.chatResend,
                    style: text.copyWith(
                      fontWeight: FontWeight.w600,
                      decoration: TextDecoration.underline,
                      decorationColor: c.error,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _retry(BuildContext context, WidgetRef ref) async {
    final result = await ref
        .read(chatControllerProvider)
        .retry(accountId, message.gid);
    if (result case Err(:final failure) when context.mounted) {
      showChatFailure(context, failure);
    }
  }
}
