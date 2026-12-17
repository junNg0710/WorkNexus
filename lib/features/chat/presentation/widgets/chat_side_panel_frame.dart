import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_borders.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/chat_colors.dart';
import '../../../../core/widgets/app_icon_button.dart';
import '../../../../l10n/app_localizations.dart';

/// The frame of the panel beside the chat: a header as tall as the chat's
/// (its tabs, or a [title] after a way back) above [child].
class ChatSidePanelFrame extends StatelessWidget {
  const ChatSidePanelFrame({
    super.key,
    this.header,
    this.title = '',
    this.subtitle,
    this.onBack,
    this.backTooltip,
    this.onClose,
    this.closeTooltip,
    this.closeIcon,
    this.action,
    required this.child,
  });

  /// Takes the title's place.
  final Widget? header;
  final String title;

  /// A quiet line under the title.
  final Widget? subtitle;

  /// Shows a back arrow before the title.
  final VoidCallback? onBack;
  final String? backTooltip;

  /// Null hides the close button (the panel resting beside the chat, which
  /// the chat's header hides).
  final VoidCallback? onClose;

  /// Close button tooltip and glyph; "Close" and an × by default.
  final String? closeTooltip;
  final IconData? closeIcon;

  /// Before the close button.
  final Widget? action;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = context.spacing;
    final escape = onBack ?? onClose;
    final panel = Container(
      width: context.sizes.chatPanel,
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(left: context.hairlineSide),
      ),
      child: Column(
        children: [
          Container(
            height: context.sizes.chatHeader,
            padding: EdgeInsets.symmetric(horizontal: s.xl),
            child: Row(
              children: [
                if (onBack case final back?) ...[
                  AppIconButton(
                    icon: LucideIcons.arrowLeft300,
                    tooltip: backTooltip ?? AppL10n.of(context).chatClosePanel,
                    onPressed: back,
                  ),
                  SizedBox(width: s.md),
                ],
                Expanded(
                  child:
                      header ??
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.typography.subtitle.copyWith(
                              color: c.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          ?subtitle,
                        ],
                      ),
                ),
                ?action,
                if (onClose case final close?)
                  AppIconButton(
                    icon: closeIcon ?? LucideIcons.x300,
                    tooltip: closeTooltip ?? AppL10n.of(context).chatClosePanel,
                    onPressed: close,
                  ),
              ],
            ),
          ),
          Expanded(
            // The rows' hover and press show on it, not under the panel's
            // own fill.
            child: Material(type: MaterialType.transparency, child: child),
          ),
        ],
      ),
    );
    // Esc from anywhere inside the panel closes it (or steps back). Always in
    // the tree: a panel that starts to lie over the chat as the window gets
    // narrow must not be built anew and lose its place.
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): ?escape},
      child: panel,
    );
  }
}

/// The margins of everything under the panel's header.
EdgeInsets chatPanelPadding(BuildContext context) => EdgeInsets.fromLTRB(
  context.spacing.xl3,
  0,
  context.spacing.xl3,
  context.spacing.xl4,
);

/// How a card of the panel is filled and outlined.
BoxDecoration chatPanelCardDecoration(BuildContext context) => BoxDecoration(
  color: context.chatColors.tile,
  borderRadius: BorderRadius.circular(context.radii.lg),
  border: Border.fromBorderSide(context.hairlineSide),
);

/// One section of the panel: a card with a hairline border.
class ChatPanelCard extends StatelessWidget {
  const ChatPanelCard({super.key, required this.child, this.padding});

  final Widget child;
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) {
    final s = context.spacing;
    return Container(
      margin: EdgeInsets.only(bottom: s.xl),
      padding: padding ?? EdgeInsets.all(s.xl),
      clipBehavior: Clip.antiAlias,
      decoration: chatPanelCardDecoration(context),
      child: Material(type: MaterialType.transparency, child: child),
    );
  }
}

/// A quiet line saying what a tab of the panel lists, or that it is empty.
class ChatPanelNote extends StatelessWidget {
  const ChatPanelNote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: context.spacing.xl),
    child: Text(
      text,
      style: context.typography.paragraph.copyWith(
        color: context.colors.textSecondary,
      ),
    ),
  );
}

/// The heading over a group of cards or rows.
class ChatPanelHeading extends StatelessWidget {
  const ChatPanelHeading(this.text, {super.key, this.quiet = false});

  final String text;

  /// Smaller and greyer: a date over a run of files.
  final bool quiet;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = context.typography;
    return Padding(
      padding: EdgeInsets.only(bottom: context.spacing.md),
      child: Text(
        text,
        style: (quiet ? t.bodySm : t.body).copyWith(
          color: quiet ? c.textSecondary : c.textPrimary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
