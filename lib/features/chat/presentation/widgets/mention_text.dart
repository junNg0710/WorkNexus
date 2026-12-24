import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_typography.dart';
import '../../domain/value_objects/ticket_reference.dart';
import 'chat_bubble_theme.dart';
import 'chat_group_scope.dart';
import 'chat_labels.dart';
import 'chat_links.dart';
import 'chat_search_marks.dart';
import 'chat_style.dart';
import 'chat_user_profile_dialog.dart';
import 'message_text_selection.dart';

/// Plain message text: `[@Name](@#id)` mentions as highlighted `@Name` (and,
/// in a group, `@all`, which opens nothing), web addresses and named tickets
/// ("Bug 1092") as tappable links. Colours and size follow the bubble.
class MentionText extends ConsumerStatefulWidget {
  const MentionText(this.text, {super.key, required this.accountId});

  final String text;

  /// Account of the chat (a mention opens that user's profile).
  final String accountId;

  @override
  ConsumerState<MentionText> createState() => _MentionTextState();
}

class _MentionTextState extends ConsumerState<MentionText> {
  final _recognizers = <TapGestureRecognizer>[];

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  void _disposeRecognizers() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
  }

  @override
  Widget build(BuildContext context) {
    _disposeRecognizers();
    final ink = ChatBubbleTheme.of(context);
    final base = context.typography.body.copyWith(
      fontSize: ink.fontSize,
      height: kChatLineHeight,
      color: ink.text,
    );
    final mention = base.copyWith(color: ink.link, fontWeight: FontWeight.w600);
    final link = base.copyWith(
      color: ink.link,
      decoration: TextDecoration.underline,
      decorationColor: ink.link,
    );
    final text = widget.text;
    final group = ChatGroupScope.of(context);
    final spans = <TextSpan>[];
    var at = 0;
    for (final m in chatTokenPattern.allMatches(text)) {
      if (m.start > at) {
        spans.add(TextSpan(text: text.substring(at, m.start)));
      } else if (spans.isNotEmpty) {
        spans.add(const TextSpan(text: ' '));
      }
      final name = m.namedGroup('mention');
      if (m.namedGroup('all') case final all?) {
        spans.add(TextSpan(text: all, style: group ? mention : null));
      } else if (name != null) {
        final userId = int.parse(m.namedGroup('mentionId')!);
        final recognizer = TapGestureRecognizer()
          ..onTap = () => ChatUserProfileDialog.show(
            context,
            accountId: widget.accountId,
            userId: userId,
          );
        _recognizers.add(recognizer);
        spans.add(
          TextSpan(text: '@$name', style: mention, recognizer: recognizer),
        );
      } else {
        final target = m[0]!;
        final ticket = ticketReferenceOf(m);
        final recognizer = TapGestureRecognizer()
          ..onTap = () => ticket == null
              ? openChatLink(ref, target)
              : openChatTicket(
                  context,
                  ref,
                  accountId: widget.accountId,
                  ticket: ticket,
                );
        _recognizers.add(recognizer);
        spans.add(TextSpan(text: target, style: link, recognizer: recognizer));
      }
      at = m.end;
    }
    if (at < text.length) spans.add(TextSpan(text: text.substring(at)));
    // Selectable through the list's one selection area, so a part of a
    // message can be copied; a right-click opens the message's menu (see
    // `MessageHoverActions`), and the span taps work as on plain text.
    return MessageTextSelection(
      child: Text.rich(
        TextSpan(
          style: base,
          children: ChatSearchMarks.of(context)?.on(spans) ?? spans,
        ),
      ),
    );
  }
}
