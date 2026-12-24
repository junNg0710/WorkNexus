import 'package:flutter/material.dart';

import '../../../../core/theme/app_borders.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/chat_colors.dart';

/// The composer's outline around everything in it. It stays the same while
/// the input is typed in: the caret alone shows where the focus is.
class ChatComposerBox extends StatelessWidget {
  const ChatComposerBox({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: context.chatColors.tile,
      borderRadius: BorderRadius.circular(context.radii.bubble),
      border: Border.all(
        color: context.colors.borderStrong,
        width: context.borders.hairline,
      ),
    ),
    child: Material(
      type: MaterialType.transparency,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    ),
  );
}
