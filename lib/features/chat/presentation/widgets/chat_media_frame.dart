import 'package:flutter/widgets.dart';

import '../../../../core/theme/app_borders.dart';
import '../../../../core/theme/app_radii.dart';
import 'chat_bubble_theme.dart';

/// The shape of a picture or a video in a chat, and the line round it: one as
/// dark or as light as what the messages stand on would run into it. A
/// sticker is a figure without a ground, so it goes without ([lined]).
class ChatMediaFrame extends StatelessWidget {
  const ChatMediaFrame({super.key, required this.child, this.lined = true});

  final Widget child;
  final bool lined;

  static BorderRadius radiusOf(BuildContext context) => BorderRadius.circular(
    ChatBubbleTheme.of(context).cardRadius ?? context.radii.lg,
  );

  @override
  Widget build(BuildContext context) {
    final radius = radiusOf(context);
    final shaped = ClipRRect(borderRadius: radius, child: child);
    if (!lined) return shaped;
    return DecoratedBox(
      // Over the picture: under it, only its own edge would show.
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        borderRadius: radius,
        border: Border.all(
          color: ChatBubbleTheme.of(context).mediaLine,
          width: context.borders.hairline,
        ),
      ),
      child: shaped,
    );
  }
}
