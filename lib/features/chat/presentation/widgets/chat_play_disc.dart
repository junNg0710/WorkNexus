import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import 'chat_video_tile_parts.dart';

/// Play, over a video's picture.
class ChatPlayDisc extends StatelessWidget {
  const ChatPlayDisc({super.key, this.size = kChatVideoDisc});

  final double size;

  @override
  Widget build(BuildContext context) => ChatVideoDisc(
    size: size,
    // Optically centred: a triangle's weight sits left of its box.
    child: Padding(
      padding: EdgeInsets.only(left: context.spacing.xxs),
      child: Icon(
        LucideIcons.play300,
        size: context.sizes.iconLg,
        color: context.colors.onScrim,
      ),
    ),
  );
}
