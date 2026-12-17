import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/chat_colors.dart';
import '../../../../core/widgets/hover_surface.dart';
import '../../../../core/widgets/privacy_mask.dart';
import '../../domain/entities/chat_message.dart';
import '../../domain/entities/chat_user.dart';
import '../../domain/usecases/cut_search_snippet.dart';
import '../../domain/value_objects/chat_privacy_part.dart';
import 'chat_labels.dart';
import 'chat_message_byline.dart';
import 'chat_privacy_mask.dart';
import 'chat_search_text.dart';

/// A message found in a chat: who sent it and when, and its text around the
/// first match, the words looked for marked in it.
class ChatSearchResultRow extends StatelessWidget {
  const ChatSearchResultRow({
    super.key,
    required this.message,
    required this.users,
    required this.words,
    required this.picked,
    required this.onTap,
  });

  final ChatMessage message;
  final Map<int, ChatUser> users;
  final RegExp? words;

  /// The one gone to last.
  final bool picked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = context.spacing;
    final t = context.typography;
    final hit = TextStyle(
      color: c.textPrimary,
      backgroundColor: context.chatColors.searchHitOther,
      fontWeight: FontWeight.w600,
    );
    // Hidden like the messages themselves; pointing at one shows it alone.
    return PrivacyRevealRegion(
      revealOnFocus: false,
      child: HoverSurface(
        selected: picked,
        color: picked ? context.chatColors.selected : null,
        borderRadius: BorderRadius.circular(context.radii.card),
        padding: EdgeInsets.all(s.md),
        onTap: onTap,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: s.lg,
          children: [
            ChatMessageAvatar(message: message, users: users),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    spacing: s.md,
                    children: [
                      Expanded(
                        child: ChatPrivacyText(
                          chatUserName(context, users, message.senderId),
                          part: ChatPrivacyPart.identity,
                          style: t.bodyStrong.copyWith(
                            color: c.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Text(
                        DateFormat('HH:mm').format(message.sentAt),
                        style: t.bodySm.copyWith(color: c.textSecondary),
                      ),
                    ],
                  ),
                  ChatPrivacyFade(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          for (final part in const CutSearchSnippet()(
                            chatSearchText(context, message, words),
                            words,
                          ))
                            TextSpan(
                              text: part.text,
                              style: part.hit ? hit : null,
                            ),
                        ],
                      ),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: t.paragraph.copyWith(color: c.textSecondary),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
