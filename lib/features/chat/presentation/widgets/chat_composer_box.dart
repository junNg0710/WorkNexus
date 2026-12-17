import 'package:flutter/material.dart';

import '../../../../core/theme/app_borders.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/chat_colors.dart';

/// The composer's outline around everything in it, in the accent while the
/// input ([focus]) is typed in.
class ChatComposerBox extends StatelessWidget {
  const ChatComposerBox({
    super.key,
    required this.focus,
    required this.children,
  });

  final FocusNode focus;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ListenableBuilder(
      listenable: focus,
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
      builder: (context, child) => DecoratedBox(
        decoration: BoxDecoration(
          color: context.chatColors.tile,
          borderRadius: BorderRadius.circular(context.radii.bubble),
          border: Border.all(
            color: focus.hasFocus ? c.accent : c.borderStrong,
            width: context.borders.hairline,
          ),
        ),
        child: child,
      ),
    );
  }
}
