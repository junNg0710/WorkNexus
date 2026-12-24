import 'package:flutter/material.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../domain/entities/chat_message.dart';
import '../../domain/value_objects/chat_media_kind.dart';
import '../../domain/value_objects/message_content.dart';
import 'bubble_tail.dart';
import 'chat_style.dart';
import 'message_body.dart';
import 'message_bubble_box.dart';
import 'message_bubble_content.dart';
import 'message_standalone_card.dart';

/// Widest an image or video is shown inline.
const double _kMaxMediaWidth = 360;

/// Whether [message] is drawn without a bubble in [style]: pictures always;
/// files too where they are cards of their own (`ChatStyle.cardsOutside`).
bool messageStandsBare(ChatStyle style, ChatMessage message) =>
    chatShowsAsMedia(message) ||
    (style.cardsOutside && !message.deleted && message.content is FileContent);

/// What holds a message's content: its bubble in the style's shape, or for a
/// [bare] one (see [messageStandsBare]) the picture or card by itself.
class MessageSurface extends StatelessWidget {
  const MessageSurface({
    super.key,
    required this.accountId,
    required this.message,
    required this.style,
    required this.bare,
    required this.alignEnd,
    required this.firstOfRun,
    required this.lastOfRun,
    required this.gutter,
    this.hung = false,
    this.tailed = false,
    this.tailTip,
    this.name,
    this.quote,
    this.footer,
  });

  final String accountId;
  final ChatMessage message;
  final ChatStyle style;
  final bool bare;
  final bool alignEnd;
  final bool firstOfRun;
  final bool lastOfRun;

  /// Previews hang on the bubble (see `MessagePreviews`).
  final bool hung;

  /// The tail's width, kept free on every message of a style with tails.
  final EdgeInsets gutter;
  final bool tailed;

  /// Where a top tail points (the avatar's centre).
  final double? tailTip;
  final Widget? name;
  final Widget? quote;

  /// The time or send state, under the content.
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final mine = message.isMine;
    if (bare) {
      final file = switch (message.content) {
        final FileContent file when !chatShowsAsMedia(message) => file,
        _ => null,
      };
      final footer = this.footer;
      return Padding(
        padding: gutter,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: file == null ? _kMaxMediaWidth : style.maxWidth,
          ),
          child: Column(
            crossAxisAlignment: alignEnd
                ? CrossAxisAlignment.end
                : CrossAxisAlignment.start,
            children: [
              if (file != null)
                MessageStandaloneCard(
                  accountId: accountId,
                  message: message,
                  file: file,
                )
              else
                MessageBody(accountId: accountId, message: message),
              if (footer != null)
                Padding(
                  padding: EdgeInsets.only(top: context.spacing.xs),
                  child: footer,
                ),
            ],
          ),
        ),
      );
    }
    final box = MessageBubbleBox(
      fill: style.bubbleFill(mine: mine),
      hoverFill: style.ink(mine: mine).hoverFill,
      borderColor: style.bubbleBorder(mine: mine),
      borderRadius: style.corners(
        mine: mine,
        firstOfRun: firstOfRun,
        lastOfRun: lastOfRun,
        withTail: tailed,
        hung: hung,
      ),
      padding: style.padding,
      mine: mine,
      tail: tailed ? style.tail : null,
      tailTip: tailTip,
      child: MessageBubbleContent(
        accountId: accountId,
        message: message,
        timeAtEnd: style.time == ChatTimePlacement.insideEnd,
        name: name,
        quote: quote,
        footer: footer,
      ),
    );
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: chatShowsWide(message) ? style.wideWidth : style.maxWidth,
      ),
      // A tailed box makes its own room for the tail.
      child: tailed ? box : Padding(padding: gutter, child: box),
    );
  }
}

/// The room a style with tails keeps beside every message, tailed or not, so
/// bubbles, media, quotes and what's under share one edge.
EdgeInsets messageGutter(ChatStyle style, {required bool alignEnd}) =>
    style.tail == null
    ? EdgeInsets.zero
    : EdgeInsets.only(
        left: alignEnd ? 0 : BubbleTail.width,
        right: alignEnd ? BubbleTail.width : 0,
      );
