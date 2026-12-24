import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../providers/wallpaper_providers.dart';
import 'chat_style.dart';
import 'chat_wallpaper.dart';

/// A centered date or time separator in the chat style's look: a pill
/// (Telegram, Zalo) or plain text (the default, ZenTao, WeChat). Over a
/// picture background (pattern or image) a plain one becomes a dark
/// translucent pill, or it would not read.
class ChatSeparator extends ConsumerWidget {
  const ChatSeparator({super.key, required this.style, required this.label});

  final ChatStyle style;
  final String label;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = style.palette;
    final onPicture = ref.watch(
      shownChatWallpaperProvider.select(chatWallpaperIsPicture),
    );
    final ownPill = style.separator == ChatSeparatorStyle.pill;
    final scrimPill = onPicture && !ownPill;
    final text = Text(
      label,
      style: context.typography.bodySmStrong.copyWith(
        color: scrimPill ? context.colors.onScrim : p.separatorText,
      ),
    );
    final Widget child = switch (style.separator) {
      _ when ownPill || scrimPill => DecoratedBox(
        decoration: BoxDecoration(
          color: scrimPill
              ? context.colors.scrim.withValues(alpha: 0.55)
              : p.separatorFill,
          borderRadius: BorderRadius.circular(context.radii.pill),
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: context.spacing.xl,
            vertical: context.spacing.xxs,
          ),
          child: text,
        ),
      ),
      ChatSeparatorStyle.plain || ChatSeparatorStyle.pill => text,
    };
    return Padding(
      padding: EdgeInsets.only(
        top: context.spacing.xl3,
        bottom: context.spacing.xs,
      ),
      child: Center(child: child),
    );
  }
}
