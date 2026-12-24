import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/settings/app_settings.dart';
import '../../../../core/settings/link_preview_mode.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/quick_settings_parts.dart';
import '../../../../core/widgets/quick_settings_segmented.dart';
import '../../../../l10n/app_localizations.dart';

/// What the chat shows under a message for its links: nothing, a short
/// preview or the cards; the line under the choice says what it does. Every
/// open chat follows it at once.
class ChatLinkPreviewsSetting extends ConsumerWidget {
  const ChatLinkPreviewsSetting({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppL10n.of(context);
    final mode = ref.watch(
      appSettingsProvider.select((s) => s.chatLinkPreviews),
    );
    return QuickSettingsField(
      label: l.chatLinkPreviews,
      stacked: true,
      control: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        spacing: context.spacing.sm,
        children: [
          QuickSettingsSegmented<LinkPreviewMode>(
            value: mode,
            options: {
              LinkPreviewMode.off: l.chatLinkPreviewsOff,
              LinkPreviewMode.minimal: l.chatLinkPreviewsMinimal,
              LinkPreviewMode.full: l.chatLinkPreviewsFull,
            },
            onChanged: ref
                .read(appSettingsProvider.notifier)
                .setChatLinkPreviews,
          ),
          Text(
            switch (mode) {
              LinkPreviewMode.off => l.chatLinkPreviewsOffHint,
              LinkPreviewMode.minimal => l.chatLinkPreviewsMinimalHint,
              LinkPreviewMode.full => l.chatLinkPreviewsFullHint,
            },
            style: context.typography.bodySm.copyWith(
              color: context.colors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
