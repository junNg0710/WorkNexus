import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/util/markdown_normalize.dart';
import '../../../../core/widgets/code_block.dart';
import '../../../../core/widgets/markdown_text.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/entities/chat_message.dart';
import '../../domain/usecases/link_ticket_references.dart';
import '../../domain/value_objects/message_content.dart';
import 'chat_bubble_theme.dart';
import 'chat_file_body.dart';
import 'chat_group_scope.dart';
import 'chat_image_body.dart';
import 'chat_labels.dart';
import 'chat_links.dart';
import 'chat_privacy_mask.dart';
import 'chat_search_marks.dart';
import 'chat_user_profile_dialog.dart';
import 'mention_text.dart';
import 'message_text_selection.dart';
import 'notification_body.dart';

/// Whether a message renders as code or formatted Markdown — content that
/// reads better given more width than a chat line (code, tables, lists).
bool chatShowsWide(ChatMessage message) =>
    !message.deleted &&
    switch (message.content) {
      CodeContent() => true,
      final TextContent content => chatRendersMarkdownContent(content),
      _ => false,
    };

/// Many clients send everything as Markdown (`text`); a message without any
/// of its syntax skips the far costlier renderer. People also paste Markdown
/// into `plain`, so that is looked for too.
bool chatRendersMarkdown(String text, {required bool markdown}) =>
    (markdown || chatLooksLikeMarkdown(text)) && hasMarkdownSyntax(text);

/// [chatRendersMarkdown] for a message's content, decided once per content:
/// the two regex scans ran for every bubble on every build. Keyed by the
/// content object, which the repository keeps while its row is unchanged, so
/// the answer outlives rebuilds and goes away with the content.
bool chatRendersMarkdownContent(TextContent content) =>
    _rendersMarkdownOf[content] ??= chatRendersMarkdown(
      content.text,
      markdown: content.markdown,
    );

final _rendersMarkdownOf = Expando<bool>('rendersMarkdown');

/// The content of a message, by content type.
class MessageBody extends StatelessWidget {
  const MessageBody({
    super.key,
    required this.accountId,
    required this.message,
  });

  final String accountId;
  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final ink = ChatBubbleTheme.of(context);
    final l = AppL10n.of(context);
    if (message.deleted) {
      return Text(
        l.chatRetracted,
        style: context.typography.body.copyWith(
          color: ink.meta,
          fontStyle: FontStyle.italic,
        ),
      );
    }
    final body = switch (message.content) {
      final TextContent content => ChatTextBody(
        accountId: accountId,
        text: content.text,
        markdown: chatRendersMarkdownContent(content),
      ),
      // Large, without a bubble (the bubble treats it as media).
      EmojiContent(:final emoji) => Text(
        emoji,
        style: context.typography.displayLg.copyWith(
          fontSize: ink.emojiSize,
          height: 1.1,
        ),
      ),
      final NotificationContent notification => NotificationBody(
        accountId: accountId,
        notification: notification,
      ),
      final ImageContent image => ChatImageBody(
        accountId: accountId,
        message: message,
        image: image,
      ),
      final FileContent file => FileBody(
        accountId: accountId,
        message: message,
        file: file,
      ),
      // The link stays in the bubble; its preview shows under it.
      LinkContent(:final url, :final title) => ChatTextBody(
        accountId: accountId,
        text: title == null || title == url ? url : '$title\n$url',
        markdown: false,
      ),
      CodeContent(:final code, :final name) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (name != null) ...[
            Text(
              name,
              style: context.typography.bodySm.copyWith(color: ink.meta),
            ),
            SizedBox(height: context.spacing.xs),
          ],
          Builder(
            builder: (context) => CodeBlock(
              code,
              fontSize: ink.fontSize - 1,
              collapsedLines: 10,
              radius: ink.blockRadius,
              marks: ChatSearchMarks.of(context),
            ),
          ),
        ],
      ),
      UnsupportedContent(:final contentType) => Text(
        l.chatUnsupportedMessage(contentType),
        style: context.typography.bodySm.copyWith(
          color: ink.meta,
          fontStyle: FontStyle.italic,
        ),
      ),
    };
    // A picture is covered whole while the privacy mode hides messages; the
    // rest fades with the bubble's insides (see MessageBubbleContent).
    return isChatPicture(message.content)
        ? ChatPrivacyCover(child: body)
        : MessageSearchMarks(
            accountId: accountId,
            message: message,
            child: body,
          );
  }
}

/// Whether [content] draws as a picture (an image, a video, a big emoji):
/// the privacy mode covers it in grey rather than fading it.
bool isChatPicture(MessageContent content) => switch (content) {
  ImageContent() || EmojiContent() => true,
  final FileContent file => isVideoFile(file),
  _ => false,
};

/// Message text — Markdown or plain with mentions and links. Link previews
/// hang under the bubble (`MessagePreviews`).
class ChatTextBody extends ConsumerWidget {
  const ChatTextBody({
    super.key,
    required this.accountId,
    required this.text,
    required this.markdown,
  });

  final String accountId;
  final String text;

  /// Render through the Markdown engine (see [chatRendersMarkdown]); plain
  /// text otherwise.
  final bool markdown;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ink = ChatBubbleTheme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (markdown)
          // Selectable like plain text (see `MentionText`).
          MessageTextSelection(
            child: MarkdownText(
              const LinkTicketReferences()(text),
              fontSize: ink.fontSize,
              height: 1.5,
              color: ink.text,
              linkColor: ink.link,
              isPlainLink: (link) => chatMentionUserId(link) != null,
              // Calls everyone: drawn like a mention, but opens nothing.
              plainMark: ChatGroupScope.of(context) ? allMentionPattern : null,
              marks: ChatSearchMarks.of(context),
              codeRadius: ink.blockRadius,
              onLinkTap: (link) => switch (chatMentionUserId(link)) {
                final userId? => ChatUserProfileDialog.show(
                  context,
                  accountId: accountId,
                  userId: userId,
                ),
                null => switch (LinkTicketReferences.parse(link)) {
                  final ticket? => openChatTicket(
                    context,
                    ref,
                    accountId: accountId,
                    ticket: ticket,
                  ),
                  null => openChatLink(ref, link),
                },
              },
            ),
          )
        else
          MentionText(text, accountId: accountId),
      ],
    );
  }
}
