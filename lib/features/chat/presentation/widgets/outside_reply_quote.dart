import 'package:flutter/material.dart';

import 'chat_bubble_theme.dart';
import 'chat_style.dart';

/// A reply's [quote] where [style] puts it over or under the bubble instead
/// of inside, in the colours that read there.
class OutsideReplyQuote extends StatelessWidget {
  const OutsideReplyQuote({
    super.key,
    required this.style,
    required this.padding,
    required this.quote,
  });

  final ChatStyle style;
  final EdgeInsets padding;
  final Widget quote;

  @override
  Widget build(BuildContext context) => ChatBubbleTheme(
    ink: style.outsideQuoteInk(),
    child: Padding(padding: padding, child: quote),
  );
}
