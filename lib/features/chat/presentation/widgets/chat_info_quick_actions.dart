import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/error/result.dart';
import '../../../../core/settings/app_settings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/chat_colors.dart';
import '../../../../core/widgets/hover_surface.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/entities/chat_conversation.dart';
import '../providers/chat_providers.dart';
import '../providers/chat_search_providers.dart';
import 'chat_search_actions.dart';
import 'chat_snack.dart';

/// Mute, search and pin, as three tiles; one that is on is tinted. When the
/// system blocks notifications the first says so instead.
class ChatInfoQuickActions extends ConsumerWidget {
  const ChatInfoQuickActions({
    super.key,
    required this.thread,
    required this.chat,
  });

  final ChatThreadKey thread;
  final ChatConversation chat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppL10n.of(context);
    final controller = ref.read(chatControllerProvider);
    final searching = ref.watch(
      chatThreadSearchProvider(thread).select((s) => s.isOpen),
    );
    final wanted = ref.watch(
      appSettingsProvider.select((s) => s.chatNotifications),
    );
    final blocked =
        wanted && ref.watch(chatNotificationPermissionProvider).value == false;
    Future<void> run(Future<Result<void>> Function() change) async {
      final result = await change();
      if (result case Err(:final failure)) {
        if (context.mounted) showChatFailure(context, failure);
      }
    }

    return Row(
      spacing: context.spacing.md,
      children: [
        _Tile(
          icon: blocked
              ? LucideIcons.bellRing300
              : chat.muted
              ? LucideIcons.bellOff300
              : LucideIcons.bell300,
          label: chat.muted ? l.chatQuickUnmute : l.chatQuickMute,
          tooltip: blocked
              ? l.chatNotificationsBlockedShort
              : chat.muted
              ? l.chatUnmuteChat
              : l.chatMuteChat,
          warn: blocked,
          on: chat.muted,
          onTap: () =>
              run(() => controller.setChatMuted(chat, muted: !chat.muted)),
        ),
        _Tile(
          icon: LucideIcons.search300,
          label: l.chatQuickSearch,
          tooltip: l.chatSearchInChat,
          on: searching,
          onTap: () => toggleChatSearch(context, ref, thread),
        ),
        _Tile(
          icon: LucideIcons.pin300,
          label: chat.starred ? l.chatQuickUnpin : l.chatQuickPin,
          tooltip: chat.starred ? l.chatUnpinChat : l.chatPinChat,
          on: chat.starred,
          onTap: () => run(
            () => controller.setChatStarred(chat, starred: !chat.starred),
          ),
        ),
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.icon,
    required this.label,
    required this.tooltip,
    required this.on,
    required this.onTap,
    this.warn = false,
  });

  final IconData icon;
  final String label;
  final String tooltip;
  final bool on;
  final bool warn;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final chat = context.chatColors;
    final s = context.spacing;
    final ink = on ? chat.ink : c.textPrimary;
    return Expanded(
      child: Tooltip(
        message: tooltip,
        child: HoverSurface(
          onTap: onTap,
          selected: on,
          semanticLabel: tooltip,
          height: context.sizes.chatHeader,
          color: on ? chat.selected : chat.tile,
          border: Border.all(color: on ? chat.selected : c.border),
          borderRadius: BorderRadius.circular(context.radii.lg),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: s.xs,
            children: [
              Icon(
                icon,
                size: context.sizes.iconMd,
                color: warn ? c.warning : ink,
              ),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.typography.bodySmStrong.copyWith(color: ink),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
